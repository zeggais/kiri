import Foundation
import Testing
@testable import KiriKit

private typealias JSON = [String: Any]

/// Run a server conversation without installing Python or a language server.
private final class PythonChannel: ByteChannel, @unchecked Sendable {
    private let lock = NSLock()
    private var handler: (@Sendable (ChannelEvent) -> Void)?
    let requests = AsyncStream<Data>.makeStream()

    func start(_ handler: @escaping @Sendable (ChannelEvent) -> Void) {
        lock.withLock { self.handler = handler }
    }

    func send(_ data: Data) { requests.continuation.yield(data) }
    func closeInput() { close() }
    func close() {
        lock.withLock { handler = nil }
        requests.continuation.finish()
    }

    func reply(_ message: JSON) throws {
        let deliver = lock.withLock { handler }
        try deliver?(.data(LSPFraming.encode(message)))
    }

    static func decode(_ frame: Data?) throws -> JSON {
        var reader = LSPFraming()
        let data = try #require(frame)
        let message = try #require(try reader.append(data).first)
        #expect(message["jsonrpc"] as? String == "2.0")
        return message
    }
}

@Suite struct PythonLanguageServerTests {
    private let file = URL(fileURLWithPath: "/tmp/é sample.py")

    @Test func launchArguments() {
        #expect(PythonLanguageServer.arguments(for: "ty") == ["server"])
        #expect(PythonLanguageServer.arguments(for: "pyright-langserver") == ["--stdio"])
        #expect(PythonLanguageServer.arguments(for: "basedpyright-langserver") == ["--stdio"])
        #expect(PythonLanguageServer.arguments(for: "pylsp").isEmpty)
    }

    @Test(.timeLimit(.minutes(1)))
    func missingEnvironmentConfig() async throws {
        let files = FileManager.default
        let folder = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try files.createDirectory(at: folder.appendingPathComponent("bin"), withIntermediateDirectories: true)
        defer { try? files.removeItem(at: folder) }
        try files.createSymbolicLink(at: folder.appendingPathComponent("bin/python"), withDestinationURL: URL(fileURLWithPath: "/usr/bin/true"))
        let channel = PythonChannel()
        defer { channel.close() }
        let server = PythonLanguageServer(root: file.deletingLastPathComponent(), channel: channel, environment: folder)
        let events = AsyncStream<PythonLanguageServer.Event>.makeStream()
        var replies = events.stream.makeAsyncIterator()
        var requests = channel.requests.stream.makeAsyncIterator()
        server.open(file: file, text: "") { events.continuation.yield($0) }
        try #require(await requests.next() == nil)
        guard case .failed(let reason) = await replies.next() else { Issue.record("Missing error"); return }
        #expect(reason.contains("pyvenv.cfg"))
    }

    @Test(.timeLimit(.minutes(1)))
    func selectedEnvironment() async throws {
        let files = FileManager.default
        let folder = files.temporaryDirectory.appendingPathComponent("Kiri venv \(UUID().uuidString)")
        try files.createDirectory(at: folder.appendingPathComponent("bin"), withIntermediateDirectories: true)
        defer { try? files.removeItem(at: folder) }
        try Data().write(to: folder.appendingPathComponent("pyvenv.cfg"))
        let python = folder.appendingPathComponent("bin/python3")
        try files.createSymbolicLink(at: python, withDestinationURL: URL(fileURLWithPath: "/usr/bin/true"))

        let channel = PythonChannel()
        let root = file.deletingLastPathComponent().appendingPathComponent("project/..", isDirectory: true)
        let server = PythonLanguageServer(root: root, channel: channel, environment: folder)
        var requests = channel.requests.stream.makeAsyncIterator()
        server.open(file: file, text: "") { _ in }
        defer { channel.close() }
        let initialize = try PythonChannel.decode(await requests.next())["params"] as? JSON
        #expect(initialize?["rootUri"] as? String == root.standardizedFileURL.absoluteString)
        let options = initialize?["initializationOptions"] as? JSON
        let configuration = options?["configuration"] as? JSON
        #expect((configuration?["environment"] as? JSON)?["python"] as? String == folder.path)
        try channel.reply(["id": 1, "result": ["capabilities": ["textDocumentSync": 1]]])
        _ = await requests.next() // initialized
        let config = try PythonChannel.decode(await requests.next())
        #expect(config["method"] as? String == "workspace/didChangeConfiguration")
        let settings = (config["params"] as? JSON)?["settings"] as? JSON
        #expect((settings?["python"] as? JSON)?["pythonPath"] as? String == python.path)
    }

    @Test(.timeLimit(.minutes(1)), arguments: [1, 2])
    func conversation(sync: Int) async throws {
        let channel = PythonChannel()
        let server = PythonLanguageServer(root: file.deletingLastPathComponent(), channel: channel)
        let events = AsyncStream<PythonLanguageServer.Event>.makeStream()
        var replies = events.stream.makeAsyncIterator()
        var requests = channel.requests.stream.makeAsyncIterator()
        func next(_ method: String) async throws -> JSON {
            let message = try PythonChannel.decode(await requests.next())
            #expect(message["method"] as? String == method)
            return message["params"] as? JSON ?? [:]
        }

        let root = file.deletingLastPathComponent()
        server.open(file: file, text: "") { events.continuation.yield($0) }
        let initialize = try await next("initialize")
        #expect(initialize["initializationOptions"] == nil)
        let folders = [["name": root.lastPathComponent, "uri": root.absoluteString]]
        #expect(initialize["workspaceFolders"] as? [[String: String]] == folders)
        let capabilities = initialize["capabilities"] as? JSON
        #expect((capabilities?["workspace"] as? JSON)?["workspaceFolders"] as? Bool == true)
        // The user edits before the server is ready.
        server.change(file: file, text: "x\n# 🍯", version: 2)
        let options: JSON = ["change": sync, "save": ["includeText": true]]
        try channel.reply(["id": 1, "result": ["capabilities": ["textDocumentSync": options, "completionProvider": [:] as JSON]]])
        _ = try await next("initialized")
        let config = try await next("workspace/didChangeConfiguration")
        #expect((config["settings"] as? JSON)?.isEmpty == true)
        let open = try await next("textDocument/didOpen")["textDocument"] as? JSON
        #expect(open?["uri"] as? String == file.absoluteString)
        #expect(open?["languageId"] as? String == "python")
        #expect(open?["text"] as? String == "x\n# 🍯")
        #expect(open?["version"] as? Int == 2)
        guard case .ready(true, false) = await replies.next() else { Issue.record("Wrong capabilities"); return }

        try channel.reply(["id": "folders", "method": "workspace/workspaceFolders"])
        let workspace = try PythonChannel.decode(await requests.next())
        #expect(workspace["id"] as? String == "folders")
        #expect(workspace["result"] as? [[String: String]] == folders)

        server.change(file: file, text: "print(missing)", version: 3)
        let changed = try await next("textDocument/didChange")
        let change = (changed["contentChanges"] as? [JSON])?.first
        #expect(change?["text"] as? String == "print(missing)")
        let range = change?["range"] as? [String: [String: Int]]
        if sync == 2 {
            #expect(range?["end"] == ["line": 1, "character": 4])
        } else {
            #expect(range == nil)
        }
        server.save(file: file)
        let saved = try await next("textDocument/didSave")
        #expect(saved["text"] as? String == "print(missing)")

        func publish(_ url: URL, version: Int, message: String) throws {
            func item(end: Int) -> JSON {
                ["message": message, "severity": 1, "range": ["start": ["line": 0, "character": 6],
                                                              "end": ["line": 0, "character": end]]]
            }
            let params: JSON = ["uri": url.absoluteString, "version": version,
                                "diagnostics": [item(end: -1), item(end: 5), item(end: Int.max), item(end: 13)]]
            try channel.reply(["method": "textDocument/publishDiagnostics", "params": params])
        }
        try publish(file, version: 2, message: "old")
        try publish(file.appendingPathExtension("other"), version: 3, message: "other file")
        try publish(file, version: 3, message: "undefined")
        guard case .diagnostics(3, let items) = await replies.next() else { Issue.record("Missing issues"); return }
        #expect(items == [.init(line: 1, column: 7, endLine: 1, endColumn: 14, message: "undefined", severity: "Error")])

        server.complete(file: file, id: 3, line: 0, character: 9)
        let request = try await next("textDocument/completion")
        #expect(request["position"] as? [String: Int] == ["line": 0, "character": 9])
        let candidates: [JSON] = [
            ["label": "missing"], ["label": "call()"], ["label": "missing"],
            ["label": "Counter", "additionalTextEdits": [["newText": "from collections import Counter\n"]]],
            ["label": "snippet", "insertTextFormat": 2], ["label": "call", "insertText": "call()"],
            ["label": "edit", "textEdit": ["newText": "other"]], ["label": "command", "command": ["command": "import"]],
            ["label": "value", "textEdit": ["newText": "value"]]
        ]
        try channel.reply(["id": 3, "result": ["items": candidates]])
        guard case .completions(3, let words) = await replies.next() else { Issue.record("Missing words"); return }
        #expect(words == ["missing", "value"])

        server.close(file: file)
        _ = try await next("textDocument/didClose")
        _ = try await next("shutdown")
        try channel.reply(["id": 2, "result": NSNull()])
        _ = try await next("exit")
    }

    @Test(.timeLimit(.minutes(1)))
    func definitions() async throws {
        let channel = PythonChannel()
        let server = PythonLanguageServer(root: file.deletingLastPathComponent(), channel: channel)
        let events = AsyncStream<PythonLanguageServer.Event>.makeStream()
        var replies = events.stream.makeAsyncIterator()
        var requests = channel.requests.stream.makeAsyncIterator()
        server.open(file: file, text: "print('🍯', name)") { events.continuation.yield($0) }
        _ = await requests.next()
        let capabilities: JSON = ["textDocumentSync": 1, "definitionProvider": true]
        try channel.reply(["id": 1, "result": ["capabilities": capabilities]])
        _ = await requests.next() // initialized
        _ = await requests.next() // didChangeConfiguration
        _ = await requests.next() // didOpen
        guard case .ready(false, true) = await replies.next() else { Issue.record("Wrong capabilities"); return }
        defer { channel.close() }

        func ask(_ id: Int) async throws {
            server.definition(file: file, id: id, line: 0, character: 12)
            let message = try PythonChannel.decode(await requests.next())
            #expect(message["method"] as? String == "textDocument/definition")
            #expect(message["id"] as? Int == id)
            let params = message["params"] as? JSON
            #expect(params?["position"] as? [String: Int] == ["line": 0, "character": 12])
            #expect((params?["textDocument"] as? JSON)?["uri"] as? String == file.absoluteString)
        }
        func check(_ id: Int, _ expected: PythonLanguageServer.Location?) async {
            guard case .definition(let actual, let location) = await replies.next() else {
                Issue.record("Missing definition response")
                return
            }
            #expect(actual == id)
            #expect(location == expected)
        }

        let other = file.deletingLastPathComponent().appendingPathComponent("source file.py")
        let range = ["start": ["line": 4, "character": 1], "end": ["line": 4, "character": 5]]
        let location: JSON = ["uri": other.absoluteString, "range": range]
        let link: JSON = ["targetUri": file.absoluteString, "targetSelectionRange": range,
                          "targetRange": ["start": ["line": 0, "character": 0], "end": range["end"]!]]
        try await ask(3)
        try channel.reply(["id": 3, "result": location])
        await check(3, .init(file: other, line: 5, column: 2))
        try await ask(4)
        try channel.reply(["id": 4, "result": [link]])
        await check(4, .init(file: file, line: 5, column: 2))

        // An edit and then a new click each invalidate a pending lookup.
        try await ask(5)
        server.change(file: file, text: "print('🍯', renamed)", version: 2)
        _ = await requests.next()
        try channel.reply(["id": 5, "result": location])
        try await ask(6)
        try await ask(7)
        try channel.reply(["id": 6, "result": link])
        try channel.reply(["id": 7, "result": [location]])
        await check(7, .init(file: other, line: 5, column: 2))

        try await ask(8)
        try channel.reply(["id": 8, "result": NSNull()])
        await check(8, nil)
        try await ask(9)
        try channel.reply(["id": 9, "error": ["message": "Unsupported"]])
        await check(9, nil)
        try await ask(10)
        let invalid = ["https://example.org/a.py", "file://host/a.py", "file:relative.py"]
        try channel.reply(["id": 10, "result": invalid.map { ["uri": $0, "range": range] as JSON }])
        await check(10, nil)
    }

    @Test(.timeLimit(.minutes(1)))
    func sharedWorkspace() async throws {
        let channel = PythonChannel()
        let root = file.deletingLastPathComponent()
        let second = root.appendingPathComponent("two.py")
        let third = root.appendingPathComponent("three.py")
        let server = PythonLanguageServer(root: root, channel: channel)
        let events = AsyncStream<(URL, PythonLanguageServer.Event)>.makeStream()
        var replies = events.stream.makeAsyncIterator()
        var requests = channel.requests.stream.makeAsyncIterator()
        func open(_ url: URL) {
            server.open(file: url, text: url.lastPathComponent) { events.continuation.yield((url, $0)) }
        }
        func next(_ method: String) async throws -> JSON {
            let message = try PythonChannel.decode(await requests.next())
            #expect(message["method"] as? String == method)
            return message
        }
        func document(_ method: String) async throws -> JSON {
            let params = try await next("textDocument/" + method)["params"] as? JSON
            return try #require(params?["textDocument"] as? JSON)
        }
        func lookupID(_ method: String) async throws -> Int {
            let request = try await next("textDocument/" + method)
            return try #require(request["id"] as? Int)
        }
        func publish(_ url: URL, version: Int) throws {
            let params: JSON = ["uri": url.absoluteString, "version": version, "diagnostics": []]
            try channel.reply(["method": "textDocument/publishDiagnostics", "params": params])
        }

        open(file)
        open(second)
        open(third)
        server.close(file: third)
        _ = try await next("initialize")
        let capabilities: JSON = ["textDocumentSync": 2, "completionProvider": [:], "definitionProvider": [:]]
        try channel.reply(["id": 1, "result": ["capabilities": capabilities]])
        _ = try await next("initialized")
        _ = try await next("workspace/didChangeConfiguration")
        var opened = Set<String>()
        for _ in 0..<2 {
            let info = try await document("didOpen")
            guard case .some((let url, .ready(true, true))) = await replies.next() else {
                Issue.record("Missing ready event")
                return
            }
            #expect(info["uri"] as? String == url.absoluteString)
            opened.insert(url.absoluteString)
        }
        #expect(opened == [file.absoluteString, second.absoluteString])
        open(third)
        let late = try await document("didOpen")
        #expect(late["uri"] as? String == third.absoluteString)
        guard case .some((third, .ready(true, true))) = await replies.next() else { Issue.record("Third file not ready"); return }

        // All three editors reuse the same local ID. Replies arrive out of order.
        server.definition(file: file, id: 3, line: 0, character: 0)
        server.complete(file: second, id: 3, line: 0, character: 0)
        server.complete(file: third, id: 3, line: 0, character: 0)
        let firstID = try await lookupID("definition")
        let secondID = try await lookupID("completion")
        let thirdID = try await lookupID("completion")
        #expect(Set([firstID, secondID, thirdID]).count == 3)
        server.change(file: third, text: "edited", version: 2)
        let changed = try await document("didChange")
        #expect(changed["uri"] as? String == third.absoluteString)
        try channel.reply(["id": thirdID, "result": [["label": "obsolete"]]])
        try channel.reply(["id": secondID, "result": [["label": "word"]]])
        try channel.reply(["id": firstID, "result": NSNull()])
        guard case .some((second, .completions(3, ["word"]))) = await replies.next(),
              case .some((file, .definition(3, nil))) = await replies.next() else {
            Issue.record("Lookups crossed documents")
            return
        }
        try publish(third, version: 1)
        try publish(second, version: 1)
        try publish(third, version: 2)
        guard case .some((second, .diagnostics(1, _))) = await replies.next(),
              case .some((third, .diagnostics(2, _))) = await replies.next() else {
            Issue.record("Diagnostics crossed documents")
            return
        }

        // Reopening the file must not accept outstanding diagnostics or requests.
        server.complete(file: third, id: 4, line: 0, character: 0)
        let oldID = try await lookupID("completion")
        server.close(file: third)
        _ = try await document("didClose")
        open(third)
        let reopened = try await document("didOpen")
        #expect(reopened["version"] as? Int == 3)
        _ = await replies.next()
        try channel.reply(["id": oldID, "result": [["label": "stale"]]])
        try publish(third, version: 2)
        try publish(third, version: 3)
        guard case .some((third, .diagnostics(1, _))) = await replies.next() else {
            Issue.record("Stale reply after reopen")
            return
        }
        for url in [second, file, third] {
            server.close(file: url)
            let closed = try await document("didClose")
            #expect(closed["uri"] as? String == url.absoluteString)
        }
        _ = try await next("shutdown")
        try channel.reply(["id": 2, "result": NSNull()])
        _ = try await next("exit")
        #expect(await requests.next() == nil)
    }

    @Test(.timeLimit(.minutes(1)))
    func initializationError() async throws {
        let channel = PythonChannel()
        let server = PythonLanguageServer(root: file.deletingLastPathComponent(), channel: channel)
        let events = AsyncStream<PythonLanguageServer.Event>.makeStream()
        var replies = events.stream.makeAsyncIterator()
        var requests = channel.requests.stream.makeAsyncIterator()
        let others = AsyncStream<PythonLanguageServer.Event>.makeStream()
        var otherReplies = others.stream.makeAsyncIterator()
        server.open(file: file, text: "") { events.continuation.yield($0) }
        server.open(file: file.appendingPathExtension("other"), text: "") { others.continuation.yield($0) }
        _ = await requests.next()
        try channel.reply(["id": 1, "error": ["message": "Unavailable"]])
        guard case .failed(let reason) = await replies.next() else { Issue.record("Missing error"); return }
        #expect(reason == "Unavailable")
        guard case .failed(let otherReason) = await otherReplies.next() else { Issue.record("Missing second error"); return }
        #expect(otherReason == reason)
        #expect(await requests.next() == nil)
    }
}
