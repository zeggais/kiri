import Foundation
import Testing
@testable import KiriKit

@Suite struct LSPFramingTests {
    @Test func oneByteAtATime() throws {
        let frame = try LSPFraming.encode(["text": "café 🍯"])
        var reader = LSPFraming()
        for byte in frame.dropLast() {
            #expect(try reader.append(Data([byte])).isEmpty)
        }
        let messages = try reader.append(frame.suffix(1))
        #expect(messages.count == 1)
        #expect(messages.first?["text"] as? String == "café 🍯")
    }

    @Test func multipleMessages() throws {
        let first = Data("Content-Type: application/vscode-jsonrpc; charset=utf-8\r\ncOntent-length: 8\r\n\r\n{\"id\":1}".utf8)
        let second = try LSPFraming.encode(["id": 2])
        var reader = LSPFraming()
        let messages = try reader.append(first + second + first.prefix(4))
        #expect(messages.compactMap { $0["id"] as? Int } == [1, 2])
        let last = try reader.append(first.dropFirst(4))
        #expect(last.first?["id"] as? Int == 1)
    }

    @Test(arguments: ["", "-1", "+1", "0", "nan", "8.0", "8388609", "2\r\ncontent-length: 2", "999999999999999999999"])
    func invalidLength(_ value: String) {
        var reader = LSPFraming()
        #expect(throws: (any Error).self) { try reader.append(Data("Content-Length: \(value)\r\n\r\n".utf8)) }
    }

    @Test func malformedFrames() {
        for frame in [String(repeating: "x", count: 8193), "Other: 2\r\n\r\n{}", "Content-Length: 2\r\n\r\n[]", "Content-Length: 1\r\n\r\n{"] {
            var reader = LSPFraming()
            #expect(throws: (any Error).self) { try reader.append(Data(frame.utf8)) }
        }
    }
}
