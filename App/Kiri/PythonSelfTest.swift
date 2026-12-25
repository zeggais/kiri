#if DEBUG || KIRI_SELFTEST
import AppKit
import KiriKit

extension SelfTest {
    /// -KiriPythonTest YES uses a local Pyright executable supplied by the test.
    static func pythonStage() async {
        guard let path = ProcessInfo.processInfo.environment["KIRI_TEST_PYRIGHT"], path.hasPrefix("/") else {
            report(false, "KIRI_TEST_PYRIGHT points to pyright-langserver")
            return
        }
        let previous = UserDefaults.standard.string(forKey: Prefs.pythonServerKey)
        let base = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let file = base.appendingPathComponent("test file.py")
        let source = "print('🍯', missing)\n"
        do {
            try FileManager.default.createDirectory(at: base, withIntermediateDirectories: false)
            defer { try? FileManager.default.removeItem(at: base) }
            try source.write(to: file, atomically: true, encoding: .utf8)
            let doc = KiriDocument(text: source)
            doc.fileURL = file
            let tab = DocumentTab(document: doc, arriving: false)
            defer { doc.updateChangeCount(.changeCleared); doc.close() }
            let editor = tab.controller
            report(tab.model.language == .python && tab.model.python == nil, "Python needs an explicit start")
            editor.startPython(URL(fileURLWithPath: path))
            guard let session = tab.model.python else { report(false, "started a Python server"); return }
            func issue(_ name: String) async -> PythonLanguageServer.Diagnostic? {
                for _ in 0..<300 {
                    if session.problem != nil { break }
                    if let item = session.issues.first(where: { $0.message.contains(name) }) { return item }
                    await settle(50)
                }
                return nil
            }
            guard let first = await issue("missing") else {
                report(false, session.problem ?? "Pyright reports the unknown name")
                return
            }
            let range = (source as NSString).range(of: "missing")
            editor.goTo(line: first.line, column: first.column)
            report(tab.container.textView.selectedRange().location == range.location, "diagnostics use UTF-16 columns")
            report(session.canComplete, "the server offers word completion")
            _ = editor.replaceText(in: range, with: "another_name", actionName: "Edit")
            let next = await issue("another_name")
            report(next != nil && !session.issues.contains { $0.message.contains("missing") },
                   "diagnostics follow unsaved edits")
            let disk = try String(contentsOf: file, encoding: .utf8)
            report(disk == source, "the server leaves the file unchanged")
            tab.replaceDocument(with: KiriDocument(text: "other"))
            report(tab.model.python == nil && !session.ready, "a replacement file stops the server")
        } catch { report(false, error.localizedDescription) }
        report(previous == UserDefaults.standard.string(forKey: Prefs.pythonServerKey), "the test leaves the server preference alone")
    }
}
#endif
