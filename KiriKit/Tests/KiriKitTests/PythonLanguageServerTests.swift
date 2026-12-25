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
}

@Suite struct PythonLanguageServerTests {
    private let file = URL(fileURLWithPath: "/tmp/é sample.py")

    @Test(.timeLimit(.minutes(1)), arguments: [1, 2])
    func conversation(sync: Int) async throws {
        let channel = PythonChannel()
        let server = PythonLanguageServer(file: file, channel: channel)
        let events = AsyncStream<PythonLanguageServer.Event>.makeStream()
        var replies = events.stream.makeAsyncIterator()
        var requests = channel.requests.stream.makeAsyncIterator()
        func next(_ method: String) async throws -> JSON {
            let frame = await requests.next()
            var reader = LSPFraming()
            let data = try #require(frame)
            let message = try #require(try reader.append(data).first)
            #expect(message["jsonrpc"] as? String == "2.0")
            #expect(message["method"] as? String == method)
            return message["params"] as? JSON ?? [:]
        }

        server.start(text: "", root: file.deletingLastPathComponent()) { events.continuation.yield($0) }
        _ = try await next("initialize")
        // The user edits before the server is ready.
        server.change(text: "x\n# 🍯", version: 2)
        let options: JSON = ["change": sync, "save": ["includeText": true]]
        try channel.reply(["id": 1, "result": ["capabilities": ["textDocumentSync": options, "completionProvider": [:] as JSON]]])
        _ = try await next("initialized")
        let open = try await next("textDocument/didOpen")["textDocument"] as? JSON
        #expect(open?["uri"] as? String == file.absoluteString)
        #expect(open?["languageId"] as? String == "python")
        #expect(open?["text"] as? String == "x\n# 🍯")
        #expect(open?["version"] as? Int == 2)
        guard case .ready(true) = await replies.next() else { Issue.record("Missing ready event"); return }

        server.change(text: "print(missing)", version: 3)
        let changed = try await next("textDocument/didChange")
        let change = (changed["contentChanges"] as? [JSON])?.first
        #expect(change?["text"] as? String == "print(missing)")
        let range = change?["range"] as? [String: [String: Int]]
        if sync == 2 {
            #expect(range?["end"] == ["line": 1, "character": 4])
        } else {
            #expect(range == nil)
        }
        server.save()
        let saved = try await next("textDocument/didSave")
        #expect(saved["text"] as? String == "print(missing)")

        func publish(_ url: URL, version: Int, message: String) throws {
            let item: JSON = ["message": message, "severity": 1, "range": ["start": ["line": 0, "character": 6]]]
            let params: JSON = ["uri": url.absoluteString, "version": version, "diagnostics": [item]]
            try channel.reply(["method": "textDocument/publishDiagnostics", "params": params])
        }
        try publish(file, version: 2, message: "old")
        try publish(file.appendingPathExtension("other"), version: 3, message: "other file")
        try publish(file, version: 3, message: "undefined")
        guard case .diagnostics(3, let items) = await replies.next() else { Issue.record("Missing issues"); return }
        #expect(items == [.init(line: 1, column: 7, message: "undefined", severity: "Error")])

        server.complete(id: 3, line: 0, character: 9)
        let request = try await next("textDocument/completion")
        #expect(request["position"] as? [String: Int] == ["line": 0, "character": 9])
        try channel.reply(["id": 3, "result": ["items": [["label": "missing"], ["label": "call()"]]]])
        guard case .completions(3, let words) = await replies.next() else { Issue.record("Missing words"); return }
        #expect(words == ["missing"])

        server.stop()
        _ = try await next("textDocument/didClose")
        _ = try await next("shutdown")
        try channel.reply(["id": 2, "result": NSNull()])
        _ = try await next("exit")
    }

    @Test(.timeLimit(.minutes(1)))
    func initializationError() async throws {
        let channel = PythonChannel()
        let server = PythonLanguageServer(file: file, channel: channel)
        let events = AsyncStream<PythonLanguageServer.Event>.makeStream()
        var replies = events.stream.makeAsyncIterator()
        var requests = channel.requests.stream.makeAsyncIterator()
        server.start(text: "", root: file.deletingLastPathComponent()) { events.continuation.yield($0) }
        _ = await requests.next()
        try channel.reply(["id": 1, "error": ["message": "Unavailable"]])
        guard case .failed(let reason) = await replies.next() else { Issue.record("Missing error"); return }
        #expect(reason == "Unavailable")
        #expect(await requests.next() == nil)
    }
}
