import Foundation

/// LSP headers count the UTF-8 bytes of the JSON object. A pipe read can
/// split any part of a message or contain several messages.
struct LSPFraming {
    private static let separator = Data("\r\n\r\n".utf8)
    private static let headerLimit = 8 << 10
    private static let bodyLimit = 8 << 20
    private var buffer = Data()
    private var bodyLength: Int?

    private enum FrameError: Error { case invalidHeader, invalidBody }

    static func encode(_ message: [String: Any]) throws -> Data {
        guard JSONSerialization.isValidJSONObject(message) else { throw FrameError.invalidBody }
        let body = try JSONSerialization.data(withJSONObject: message)
        guard body.count <= bodyLimit else { throw FrameError.invalidBody }
        return Data("Content-Length: \(body.count)\r\n\r\n".utf8) + body
    }

    mutating func append(_ bytes: Data) throws -> [[String: Any]] {
        buffer.append(bytes)
        var messages: [[String: Any]] = []
        while !buffer.isEmpty {
            if bodyLength == nil {
                guard let end = buffer.prefix(Self.headerLimit).range(of: Self.separator) else {
                    if buffer.count >= Self.headerLimit { throw FrameError.invalidHeader }
                    break
                }
                bodyLength = try Self.length(in: buffer[..<end.lowerBound])
                buffer.removeFirst(end.upperBound - buffer.startIndex)
            }
            guard let length = bodyLength, buffer.count >= length else { break }
            guard let message = try JSONSerialization.jsonObject(with: buffer.prefix(length)) as? [String: Any] else {
                throw FrameError.invalidBody
            }
            messages.append(message)
            buffer.removeFirst(length)
            bodyLength = nil
        }
        return messages
    }

    private static func length(in header: Data) throws -> Int {
        guard let text = String(data: header, encoding: .ascii) else { throw FrameError.invalidHeader }
        var length: Int?
        for line in text.components(separatedBy: "\r\n") {
            guard let colon = line.firstIndex(of: ":") else { throw FrameError.invalidHeader }
            guard line[..<colon].lowercased() == "content-length" else { continue }
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            guard length == nil, value.allSatisfy(\.isNumber), let count = Int(value), (1...bodyLimit).contains(count) else {
                throw FrameError.invalidHeader
            }
            length = count
        }
        guard let length else { throw FrameError.invalidHeader }
        return length
    }
}
