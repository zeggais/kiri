import Foundation
import Testing
@testable import KiriKit

@Suite struct PythonEnvironmentTests {
    private let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    private func write(_ path: String, _ text: String = "") throws {
        let url = folder.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    private func makeEnvironment() throws {
        try write("pyvenv.cfg")
        try write("bin/python3", "#!/bin/sh\ntouch \"$(dirname \"$0\")/ran\"\n")
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.appendingPathComponent("bin/python3").path)
    }

    @Test func emptyEnvironment() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try makeEnvironment()
        let environment = try PythonEnvironment(folder: folder)
        #expect(environment.folder == folder)
        #expect(environment.interpreter == folder.appendingPathComponent("bin/python3"))
        #expect(environment.packages.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: folder.appendingPathComponent("bin/ran").path))
    }

    @Test func readsBothFormatsAndSkipsBrokenMetadata() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try makeEnvironment()
        let python = folder.appendingPathComponent("bin/python")
        try FileManager.default.createSymbolicLink(atPath: python.path, withDestinationPath: "python3")
        let site = "lib/python3.13/site-packages"
        try write("\(site)/zeta.dist-info/METADATA", "Metadata-Version: 2.4\r\nName: Zeta\r\nVersion: 1.2.0\r\n")
        try write("\(site)/old.egg-info/PKG-INFO", "version: 0.9rc1\nName:  alpha-tools  \n")
        try write("\(site)/legacy.egg-info", "Name: legacy\nVersion: 1.0\n")
        try write("\(site)/broken.dist-info/METADATA", "Name: broken\n\nVersion: in the description")
        try write("\(site)/empty.dist-info/METADATA", "Name:  \nVersion: 42\n")
        try write("\(site)/missing.egg-info/README")
        try write("lib/python3.14t/site-packages/other.dist-info/METADATA", "Name: beta\nVersion: 2+local")
        let environment = try PythonEnvironment(folder: folder)
        #expect(environment.interpreter == python)
        #expect(environment.packages == [.init(name: "alpha-tools", version: "0.9rc1"),
                                         .init(name: "beta", version: "2+local"),
                                         .init(name: "legacy", version: "1.0"),
                                         .init(name: "Zeta", version: "1.2.0")])
    }

    @Test func rejectsInvalidEnvironments() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(throws: (any Error).self) { try PythonEnvironment(folder: folder) }
        try write("bin/python")
        #expect(throws: (any Error).self) { try PythonEnvironment(folder: folder) }
        try write("pyvenv.cfg")
        #expect(throws: (any Error).self) { try PythonEnvironment(folder: folder) }
    }
}
