import Foundation

/// One local Python file and one server on standard input and output.
/// The queue owns all protocol state. ProcessChannel writes on its own queue.
public final class PythonLanguageServer: @unchecked Sendable {
    public struct Diagnostic: Sendable, Equatable {
        /// One-based, in UTF-16 units, for the editor's Go to Line.
        public let line: Int
        public let column: Int
        public let message: String
        public let severity: String
    }

    public enum Event: Sendable {
        case ready(completion: Bool)
        case diagnostics(version: Int, [Diagnostic])
        case completions(id: Int, [String])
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
    private var completionID: Int?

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
        let name = executable.lastPathComponent
        let stdio = ["pyright-langserver", "basedpyright-langserver", "langserver.index.js"].contains(name)
        return ProcessChannel(executable: executable, arguments: stdio ? ["--stdio"] : [], environment: env)
    }

    public func start(text: String, root: URL, report: @escaping @Sendable (Event) -> Void) {
        queue.async { [self] in
            self.report = report
            self.text = text
            channel.start { [self] event in queue.async { self.receive(event) } }
            let capabilities: JSON = [
                "textDocument": ["completion": [:], "publishDiagnostics": ["versionSupport": true],
                                 "synchronization": ["didSave": true]],
                "general": ["positionEncodings": ["utf-16"]]
            ]
            send(["id": 1, "method": "initialize", "params": [
                "processId": ProcessInfo.processInfo.processIdentifier,
                "rootUri": root.absoluteString, "capabilities": capabilities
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
            completionID = nil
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

    /// Request IDs 1 and 2 belong to initialize and shutdown.
    public func complete(id: Int, line: Int, character: Int) {
        queue.async { [self] in
            guard state == .running else { return }
            completionID = id
            send(["id": id, "method": "textDocument/completion", "params": [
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
                // No server-initiated operations (in particular, workspace edits).
                send(["id": id, "error": ["code": -32601, "message": "Method not supported"] as JSON])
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
        } else if id == completionID, state == .running {
            completionID = nil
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
        notify("textDocument/didOpen", ["textDocument": ["uri": file.absoluteString, "languageId": "python",
                                                         "version": version, "text": text] as JSON])
        report?(.ready(completion: capabilities["completionProvider"] is JSON))
    }

    private func diagnostics(_ params: JSON) {
        guard let uri = params["uri"] as? String, let url = URL(string: uri), url.isFileURL,
              url.standardizedFileURL.path == file.path,
              (params["version"] as? Int ?? version) == version,
              let diagnostics = params["diagnostics"] as? [JSON] else { return }
        let items = diagnostics.compactMap { item -> Diagnostic? in
            guard let start = (item["range"] as? JSON)?["start"] as? JSON,
                  let line = start["line"] as? Int, let column = start["character"] as? Int,
                  Int32(exactly: line) != nil, Int32(exactly: column) != nil, line >= 0, column >= 0,
                  let message = item["message"] as? String else { return nil }
            let severity = [1: "Error", 2: "Warning", 3: "Info", 4: "Hint"][item["severity"] as? Int ?? 0] ?? "Issue"
            return Diagnostic(line: line + 1, column: column + 1, message: message, severity: severity)
        }
        report?(.diagnostics(version: version, items))
    }
}
