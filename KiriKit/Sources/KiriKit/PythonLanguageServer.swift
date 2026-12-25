import Foundation

/// One Python server for the open files of a workspace.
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
        case ready(completion: Bool, definition: Bool)
        case diagnostics(version: Int, [Diagnostic])
        case completions(id: Int, [String])
        case definition(id: Int, Location?)
        case failed(String)
    }

    private typealias JSON = [String: Any]
    private enum State { case starting, running, stopping, ended }
    private let queue = DispatchQueue(label: "se.hellsoft.kiri.python", qos: .userInitiated)
    private let channel: any ByteChannel
    private let root: URL
    private let environment: URL?
    private var settings: JSON = [:]
    private var folders: [[String: String]] { [["name": root.lastPathComponent, "uri": root.absoluteString]] }
    private var framing = LSPFraming()
    private var state = State.starting
    private var failure: String?
    private var incremental = false
    private var completion = false
    private var definition = false
    private var saveIncludesText: Bool?
    private enum Lookup: String { case completion, definition }

    /// The editor starts numbering requests and versions again for every tab.
    /// The server sees unique request IDs and increasing versions for each URI.
    private final class Document {
        let file: URL
        let report: @Sendable (Event) -> Void
        let versionOffset: Int
        var text: String
        var version = 1
        var serverVersion: Int { versionOffset + version }
        var end: JSON = [:]
        var lookup: (serverID: Int, editorID: Int, kind: Lookup)?

        init(file: URL, text: String, versionOffset: Int, report: @escaping @Sendable (Event) -> Void) {
            self.file = file
            self.text = text
            self.versionOffset = versionOffset
            self.report = report
        }

        func updateEnd() {
            let lines = LineIndex(text)
            let last = lines.lineCount - 1
            end = ["line": last, "character": lines.range(ofLine: last).count]
        }
    }

    private var documents: [String: Document] = [:]
    private var closedVersions: [String: Int] = [:]
    private var requestID = 2 // IDs 1 and 2 belong to initialize and shutdown.

    public init(root: URL, channel: any ByteChannel, environment: URL? = nil) {
        // Use the same path spelling for the workspace and its documents.
        // ty treats /private/tmp and /tmp as different workspaces.
        self.root = root.standardizedFileURL
        self.channel = channel
        self.environment = environment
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

    public func open(file: URL, text: String, report: @escaping @Sendable (Event) -> Void) {
        queue.async { [self] in
            guard state == .starting || state == .running else {
                report(.failed(failure ?? "The server has stopped."))
                return
            }
            let file = file.standardizedFileURL
            guard documents[file.path] == nil else {
                report(.failed("The server already has this file open."))
                return
            }
            let document = Document(file: file, text: text, versionOffset: closedVersions.removeValue(forKey: file.path) ?? 0,
                                    report: report)
            documents[file.path] = document
            if state == .running { didOpen(document); return }
            guard documents.count == 1 else { return }
            // ty uses the process's working directory if only rootUri is set.
            let capabilities: JSON = [
                "workspace": ["workspaceFolders": true],
                "textDocument": ["completion": [:], "definition": ["linkSupport": true],
                                 "publishDiagnostics": ["versionSupport": true], "synchronization": ["didSave": true]],
                "general": ["positionEncodings": ["utf-16"]]
            ]
            var params: JSON = [
                "processId": ProcessInfo.processInfo.processIdentifier,
                "rootUri": root.absoluteString, "workspaceFolders": folders, "capabilities": capabilities
            ]
            if let environment {
                let python: URL
                do { python = try PythonEnvironment.interpreter(in: environment) }
                catch {
                    fail(error.localizedDescription)
                    return
                }
                // ty reads the folder during initialization. Pyright and Basedpyright
                // take the interpreter path in the subsequent settings notification.
                params["initializationOptions"] = ["configuration": ["environment": ["python": environment.path]]]
                settings["python"] = ["pythonPath": python.path]
            }
            channel.start { [self] event in queue.async { self.receive(event) } }
            send(["id": 1, "method": "initialize", "params": params])
            queue.asyncAfter(deadline: .now() + 15) { [weak self] in
                if self?.state == .starting { self?.fail("The server did not initialize within 15 seconds.") }
            }
        }
    }

    public func change(file: URL, text: String, version: Int) {
        queue.async { [self] in
            guard let doc = documents[file.standardizedFileURL.path], version > doc.version else { return }
            doc.text = text
            doc.version = version
            doc.lookup = nil
            guard state == .running else { return }
            var change: JSON = ["text": text]
            if incremental {
                // A single replacement, expressed in the previous snapshot's coordinates.
                change["range"] = ["start": ["line": 0, "character": 0], "end": doc.end]
                doc.updateEnd()
            }
            let identifier: JSON = ["uri": doc.file.absoluteString, "version": doc.serverVersion]
            notify("textDocument/didChange", ["textDocument": identifier, "contentChanges": [change]])
        }
    }

    public func save(file: URL) {
        queue.async { [self] in
            guard state == .running, let saveIncludesText, let doc = documents[file.standardizedFileURL.path] else { return }
            var params: JSON = ["textDocument": ["uri": doc.file.absoluteString]]
            if saveIncludesText { params["text"] = doc.text }
            notify("textDocument/didSave", params)
        }
    }

    public func complete(file: URL, id: Int, line: Int, character: Int) {
        request(.completion, file: file, id: id, line: line, character: character)
    }

    public func definition(file: URL, id: Int, line: Int, character: Int) {
        request(.definition, file: file, id: id, line: line, character: character)
    }

    /// Only the last lookup in the current text can move a tab's caret.
    private func request(_ kind: Lookup, file: URL, id: Int, line: Int, character: Int) {
        queue.async { [self] in
            guard state == .running, let doc = documents[file.standardizedFileURL.path] else { return }
            requestID += 1
            doc.lookup = (requestID, id, kind)
            send(["id": requestID, "method": "textDocument/\(kind.rawValue)", "params": [
                "textDocument": ["uri": doc.file.absoluteString],
                "position": ["line": line, "character": character]
            ] as JSON])
        }
    }

    public func close(file: URL) {
        queue.async { [self] in
            guard let doc = documents.removeValue(forKey: file.standardizedFileURL.path) else { return }
            if state == .running {
                closedVersions[doc.file.path] = doc.serverVersion
                notify("textDocument/didClose", ["textDocument": ["uri": doc.file.absoluteString]])
            }
            guard documents.isEmpty else { return }
            guard state == .running else {
                state = .ended
                channel.close()
                return
            }
            state = .stopping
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
        failure = message
        for doc in documents.values { doc.report(.failed(message)) }
        documents.removeAll()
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
            initialized(capabilities)
        } else if id == 2, state == .stopping {
            state = .ended
            send(["method": "exit"])
            channel.closeInput()
        } else if state == .running, let doc = documents.values.first(where: { $0.lookup?.serverID == id }),
                  let lookup = doc.lookup {
            doc.lookup = nil
            if lookup.kind == .definition {
                let targets = result.map { [$0] } ?? message["result"] as? [JSON] ?? []
                doc.report(.definition(id: lookup.editorID, targets.lazy.compactMap(Self.location).first))
                return
            }
            let items = result?["items"] as? [JSON] ?? message["result"] as? [JSON] ?? []
            doc.report(.completions(id: lookup.editorID, Self.words(in: items)))
        }
    }

    /// AppKit inserts just the label. Omit suggestions that need an import,
    /// a snippet or a different replacement, and keep the server's order.
    private static func words(in items: [JSON]) -> [String] {
        var seen = Set<String>()
        return items.compactMap { item in
            guard let word = item["label"] as? String, !word.isEmpty,
                  word.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" }),
                  item["insertTextFormat"] as? Int != 2, item["command"] == nil,
                  (item["additionalTextEdits"] as? [JSON])?.isEmpty != false,
                  (item["insertText"] as? String ?? word) == word,
                  ((item["textEdit"] as? JSON)?["newText"] as? String ?? word) == word,
                  seen.insert(word).inserted else { return nil }
            return word
        }
    }

    private func initialized(_ capabilities: JSON) {
        let sync = capabilities["textDocumentSync"]
        let options = sync as? JSON
        let kind = options?["change"] as? Int ?? sync as? Int
        guard kind == 1 || kind == 2, (capabilities["positionEncoding"] as? String ?? "utf-16") == "utf-16" else {
            fail("This server does not support UTF-16 document synchronization.")
            return
        }
        incremental = kind == 2
        completion = capabilities["completionProvider"] is JSON
        let provider = capabilities["definitionProvider"]
        definition = provider as? Bool == true || provider is JSON
        if let save = options?["save"] as? JSON { saveIncludesText = save["includeText"] as? Bool ?? false }
        if options?["save"] as? Bool == true { saveIncludesText = false }
        state = .running
        notify("initialized", [:])
        // Basedpyright waits for client settings when workspace folders are enabled.
        notify("workspace/didChangeConfiguration", ["settings": settings])
        for doc in documents.values { didOpen(doc) }
    }

    private func didOpen(_ doc: Document) {
        if incremental { doc.updateEnd() }
        let item: JSON = ["uri": doc.file.absoluteString, "languageId": "python",
                          "version": doc.serverVersion, "text": doc.text]
        notify("textDocument/didOpen", ["textDocument": item])
        if state == .running { doc.report(.ready(completion: completion, definition: definition)) }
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
        guard let file = Self.localFile(params["uri"]), let doc = documents[file.path],
              (params["version"] as? Int ?? doc.serverVersion) == doc.serverVersion,
              let diagnostics = params["diagnostics"] as? [JSON] else { return }
        let items = diagnostics.compactMap { item -> Diagnostic? in
            guard let range = item["range"] as? JSON, let start = Self.position(range["start"]),
                  let end = Self.position(range["end"]), start <= end,
                  let message = item["message"] as? String else { return nil }
            let severity = [1: "Error", 2: "Warning", 3: "Info", 4: "Hint"][item["severity"] as? Int ?? 0] ?? "Issue"
            return Diagnostic(line: start.line, column: start.column, endLine: end.line, endColumn: end.column,
                              message: message, severity: severity)
        }
        doc.report(.diagnostics(version: doc.version, items))
    }
}
