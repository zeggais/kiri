import Foundation

/// One local Python file and one server on standard input and output.
/// The queue owns all protocol state. ProcessChannel writes on its own queue.
public final class PythonLanguageServer: @unchecked Sendable {
    public struct Diagnostic: Sendable, Equatable {
        /// One-based, in UTF-16 units, for the editor's Go to Line.
        public let line: Int
        public let column: Int
        /// The first position after the marked text, also one-based.
        public let endLine: Int
        public let endColumn: Int
        public let message: String
        public let severity: String
    }

    public struct Location: Sendable, Equatable {
        public let file: URL
        /// One-based, in UTF-16 units.
        public let line: Int
        public let column: Int
    }

    public enum Event: Sendable {
        case ready(completion: Bool)
        case diagnostics(version: Int, [Diagnostic])
        case completions(id: Int, [String])
        case definition(id: Int, Location?)
        case failed(String)
    }

    private typealias JSON = [String: Any]
    private enum State { case starting, running, stopping, ended }
    private let queue = DispatchQueue(label: "se.hellsoft.kiri.python", qos: .userInitiated)
    private let channel: any ByteChannel
    private let file: URL
    private var framing = LSPFraming()
    private var state = State.starting
    private var report: (@Sendable (Event) -> Void)?
    private var text = ""
    private var version = 1
    private var incremental = false
    private var end: JSON = [:]
    private var saveIncludesText: Bool?
    private var folders: [[String: String]] = []
    private enum Lookup: String { case completion, definition }
    private var lookup: (id: Int, kind: Lookup)?

    public init(file: URL, channel: any ByteChannel) {
        self.file = file.standardizedFileURL
        self.channel = channel
    }

    /// The selected program may be a script with an env shebang. Finder
    /// does not include Homebrew or the user's local bin folder in PATH.
    public static func process(_ executable: URL) -> ProcessChannel {
        var env = ProcessInfo.processInfo.environment
        let paths = [executable.deletingLastPathComponent().path, "/opt/homebrew/bin", "/usr/local/bin",
                     NSHomeDirectory() + "/.local/bin", env["PATH"] ?? "/usr/bin:/bin"]
        env["PATH"] = paths.joined(separator: ":")
        return ProcessChannel(executable: executable, arguments: arguments(for: executable.lastPathComponent), environment: env)
    }

    static func arguments(for name: String) -> [String] {
        switch name {
        case "ty": ["server"]
        case "pyright-langserver", "basedpyright-langserver", "langserver.index.js": ["--stdio"]
        default: []
        }
    }

    public func start(text: String, root: URL, report: @escaping @Sendable (Event) -> Void) {
        queue.async { [self] in
            self.report = report
            self.text = text
            channel.start { [self] event in queue.async { self.receive(event) } }
            // ty uses the process's working directory if only rootUri is set.
            folders = [["name": root.lastPathComponent, "uri": root.absoluteString]]
            let capabilities: JSON = [
                "workspace": ["workspaceFolders": true],
                "textDocument": ["completion": [:], "definition": ["linkSupport": true],
                                 "publishDiagnostics": ["versionSupport": true], "synchronization": ["didSave": true]],
                "general": ["positionEncodings": ["utf-16"]]
            ]
            send(["id": 1, "method": "initialize", "params": [
                "processId": ProcessInfo.processInfo.processIdentifier,
                "rootUri": root.absoluteString, "workspaceFolders": folders, "capabilities": capabilities
            ] as JSON])
            queue.asyncAfter(deadline: .now() + 15) { [weak self] in
                if self?.state == .starting { self?.fail("The server did not initialize within 15 seconds.") }
            }
        }
    }

    public func change(text: String, version: Int) {
        queue.async { [self] in
            guard version > self.version else { return }
            self.text = text
            self.version = version
            lookup = nil
            guard state == .running else { return }
            var change: JSON = ["text": text]
            if incremental {
                // A single replacement, expressed in the previous snapshot's coordinates.
                change["range"] = ["start": ["line": 0, "character": 0], "end": end]
                updateEnd()
            }
            notify("textDocument/didChange", ["textDocument": ["uri": file.absoluteString, "version": version] as JSON,
                                              "contentChanges": [change]])
        }
    }

    private func updateEnd() {
        let lines = LineIndex(text)
        let last = lines.lineCount - 1
        end = ["line": last, "character": lines.range(ofLine: last).count]
    }

    public func save() {
        queue.async { [self] in
            guard state == .running, let saveIncludesText else { return }
            var params: JSON = ["textDocument": ["uri": file.absoluteString]]
            if saveIncludesText { params["text"] = text }
            notify("textDocument/didSave", params)
        }
    }

    public func complete(id: Int, line: Int, character: Int) {
        request(.completion, id: id, line: line, character: character)
    }

    public func definition(id: Int, line: Int, character: Int) {
        request(.definition, id: id, line: line, character: character)
    }

    /// Only the last lookup in the current text can move the caret.
    /// Request IDs 1 and 2 belong to initialize and shutdown.
    private func request(_ kind: Lookup, id: Int, line: Int, character: Int) {
        queue.async { [self] in
            guard state == .running else { return }
            lookup = (id, kind)
            send(["id": id, "method": "textDocument/\(kind.rawValue)", "params": [
                "textDocument": ["uri": file.absoluteString],
                "position": ["line": line, "character": character]
            ] as JSON])
        }
    }

    public func stop() {
        queue.async { [self] in
            report = nil
            guard state == .running else {
                if state == .starting { state = .ended; channel.close() }
                return
            }
            state = .stopping
            notify("textDocument/didClose", ["textDocument": ["uri": file.absoluteString]])
            send(["id": 2, "method": "shutdown"])
            queue.asyncAfter(deadline: .now() + 2) { [channel] in channel.close() }
        }
    }

    private func notify(_ method: String, _ params: JSON) {
        send(["method": method, "params": params])
    }

    private func send(_ message: JSON) {
        var message = message
        message["jsonrpc"] = "2.0"
        do { channel.send(try LSPFraming.encode(message)) }
        catch { fail("Could not encode the request.") }
    }

    private func fail(_ message: String) {
        state = .ended
        report?(.failed(message))
        report = nil
        channel.close()
    }

    private func receive(_ event: ChannelEvent) {
        guard state != .ended else { return }
        switch event {
        case .errorOutput: break
        case .ended(let reason):
            fail(reason.message.isEmpty ? "The server stopped (status \(reason.status))." : String(reason.message.suffix(500)))
        case .data(let data):
            do {
                for message in try framing.append(data) where state != .ended { handle(message) }
            } catch { fail("The server sent an invalid or oversized LSP message.") }
        }
    }

    private func handle(_ message: JSON) {
        if let method = message["method"] as? String {
            if let id = message["id"] {
                if method == "workspace/workspaceFolders" {
                    send(["id": id, "result": folders])
                } else {
                    send(["id": id, "error": ["code": -32601, "message": "Method not supported"] as JSON])
                }
            } else if method == "textDocument/publishDiagnostics", state == .running,
                      let params = message["params"] as? JSON {
                diagnostics(params)
            }
            return
        }
        guard let id = message["id"] as? Int else { return }
        let result = message["result"] as? JSON
        if id == 1, state == .starting {
            guard let capabilities = result?["capabilities"] as? JSON else {
                fail((message["error"] as? JSON)?["message"] as? String ?? "Could not initialize the server.")
                return
            }
            open(capabilities)
        } else if id == 2, state == .stopping {
            state = .ended
            send(["method": "exit"])
            channel.closeInput()
        } else if let lookup, id == lookup.id, state == .running {
            self.lookup = nil
            if lookup.kind == .definition {
                let targets = result.map { [$0] } ?? message["result"] as? [JSON] ?? []
                report?(.definition(id: id, targets.lazy.compactMap(Self.location).first))
                return
            }
            let items = result?["items"] as? [JSON] ?? message["result"] as? [JSON] ?? []
            // AppKit inserts one word. Never apply snippets or extra workspace edits.
            let words = items.compactMap { item -> String? in
                guard let word = item["label"] as? String, !word.isEmpty,
                      word.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" }) else { return nil }
                return word
            }
            report?(.completions(id: id, words))
        }
    }

    private func open(_ capabilities: JSON) {
        let sync = capabilities["textDocumentSync"]
        let options = sync as? JSON
        let kind = options?["change"] as? Int ?? sync as? Int
        guard kind == 1 || kind == 2, (capabilities["positionEncoding"] as? String ?? "utf-16") == "utf-16" else {
            fail("This server does not support UTF-16 document synchronization.")
            return
        }
        incremental = kind == 2
        if incremental { updateEnd() }
        if let save = options?["save"] as? JSON { saveIncludesText = save["includeText"] as? Bool ?? false }
        if options?["save"] as? Bool == true { saveIncludesText = false }
        state = .running
        notify("initialized", [:])
        // Basedpyright waits for client settings when workspace folders are enabled.
        notify("workspace/didChangeConfiguration", ["settings": [:] as JSON])
        notify("textDocument/didOpen", ["textDocument": ["uri": file.absoluteString, "languageId": "python",
                                                         "version": version, "text": text] as JSON])
        report?(.ready(completion: capabilities["completionProvider"] is JSON))
    }

    private static func localFile(_ value: Any?) -> URL? {
        guard let uri = value as? String, let url = URL(string: uri), url.isFileURL,
              (url.host ?? "").isEmpty || url.host == "localhost", url.user == nil, url.port == nil,
              url.path.hasPrefix("/"), !url.path.contains("\0") else { return nil }
        return url.standardizedFileURL
    }

    private static func position(_ value: Any?) -> (line: Int, column: Int)? {
        guard let position = value as? JSON,
              let line = position["line"] as? Int, let column = position["character"] as? Int,
              Int32(exactly: line) != nil, Int32(exactly: column) != nil, line >= 0, column >= 0 else { return nil }
        return (line + 1, column + 1)
    }

    private static func location(_ target: JSON) -> Location? {
        // A LocationLink's selection points at the name inside the full definition.
        guard let file = localFile(target["targetUri"] ?? target["uri"]),
              let range = (target["targetSelectionRange"] ?? target["targetRange"] ?? target["range"]) as? JSON,
              let start = position(range["start"]) else { return nil }
        return Location(file: file, line: start.line, column: start.column)
    }

    private func diagnostics(_ params: JSON) {
        guard Self.localFile(params["uri"])?.path == file.path,
              (params["version"] as? Int ?? version) == version,
              let diagnostics = params["diagnostics"] as? [JSON] else { return }
        let items = diagnostics.compactMap { item -> Diagnostic? in
            guard let range = item["range"] as? JSON, let start = Self.position(range["start"]),
                  let end = Self.position(range["end"]), start <= end,
                  let message = item["message"] as? String else { return nil }
            let severity = [1: "Error", 2: "Warning", 3: "Info", 4: "Hint"][item["severity"] as? Int ?? 0] ?? "Issue"
            return Diagnostic(line: start.line, column: start.column, endLine: end.line, endColumn: end.column,
                              message: message, severity: severity)
        }
        report?(.diagnostics(version: version, items))
    }
}
