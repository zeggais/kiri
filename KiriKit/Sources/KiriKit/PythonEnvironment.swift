import Foundation

/// Inspect a virtual environment on disk without running its interpreter or importing packages.
public struct PythonEnvironment: Sendable {
    public struct Package: Sendable, Equatable {
        public let name: String
        public let version: String
    }

    public let folder: URL
    public let interpreter: URL
    public let packages: [Package]

    private enum Problem: LocalizedError {
        case unreadable, missingConfig, missingPython

        var errorDescription: String? {
            switch self {
            case .unreadable: "Cannot read the selected environment folder."
            case .missingConfig: "Choose a Python virtual environment folder that contains pyvenv.cfg."
            case .missingPython: "The environment needs an executable bin/python or bin/python3."
            }
        }
    }

    /// Keep the link inside bin even when it points at a shared Python.
    public static func interpreter(in folder: URL) -> URL? {
        guard folder.isFileURL else { return nil }
        let candidates = ["bin/python", "bin/python3"].map { folder.appendingPathComponent($0) }
        return candidates.first { isFile($0) && FileManager.default.isExecutableFile(atPath: $0.path) }
    }

    public init(folder: URL) throws {
        let files = FileManager.default
        guard folder.isFileURL, files.isReadableFile(atPath: folder.path),
              (try? folder.resolvingSymlinksInPath().resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else {
            throw Problem.unreadable
        }
        let config = folder.appendingPathComponent("pyvenv.cfg")
        guard Self.isFile(config), files.isReadableFile(atPath: config.path) else { throw Problem.missingConfig }
        guard let python = Self.interpreter(in: folder) else { throw Problem.missingPython }
        self.folder = folder
        interpreter = python
        var found: [Package] = []
        for lib in try Self.contents(folder.appendingPathComponent("lib")) where lib.lastPathComponent.hasPrefix("python") {
            for entry in try Self.contents(lib.appendingPathComponent("site-packages")) {
                let metadata: String
                switch entry.pathExtension {
                case "dist-info": metadata = "METADATA"
                case "egg-info": metadata = "PKG-INFO"
                default: continue
                }
                if let package = Self.read(entry.appendingPathComponent(metadata)) { found.append(package) }
            }
        }
        packages = found.sorted { $0.name.caseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private static func isFile(_ url: URL) -> Bool {
        (try? url.resolvingSymlinksInPath().resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
    }

    private static func contents(_ folder: URL) throws -> [URL] {
        let files = FileManager.default
        guard files.fileExists(atPath: folder.path) else { return [] }
        return try files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
    }

    /// Only read the start of the headers. The description can contain any text.
    private static func read(_ url: URL) -> Package? {
        guard isFile(url), let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        guard let data = try? handle.read(upToCount: 64 << 10) else { return nil }
        var name = "", version = ""
        for line in String(decoding: data, as: UTF8.self).split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
            if line.isEmpty { break }
            guard let colon = line.firstIndex(of: ":") else { continue }
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            switch line[..<colon].lowercased() {
            case "name": name = value
            case "version": version = value
            default: continue
            }
            if !name.isEmpty, !version.isEmpty { return Package(name: name, version: version) }
        }
        return nil
    }
}
