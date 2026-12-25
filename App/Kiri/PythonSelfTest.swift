#if DEBUG || KIRI_SELFTEST
import AppKit
import KiriKit

extension SelfTest {
    /// -KiriPythonTest YES uses a real language server and two temporary files.
    static func pythonStage() async {
        let environment = ProcessInfo.processInfo.environment
        guard let path = environment["KIRI_TEST_PYTHON_SERVER"] ?? environment["KIRI_TEST_PYRIGHT"],
              path.hasPrefix("/") else {
            report(false, "KIRI_TEST_PYTHON_SERVER points to ty or pyright-langserver")
            return
        }
        let previous = UserDefaults.standard.string(forKey: Prefs.pythonServerKey)
        let base = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let file = base.appendingPathComponent("test file.py")
        let helper = base.appendingPathComponent("helper.py")
        let helperSource = "# definition\nanswer = 42\n"
        let source = "import helper\nlocal_value = 1\nprint('🍯', missing, local_value, helper.answer)\n"
        do {
            try FileManager.default.createDirectory(at: base, withIntermediateDirectories: false)
            defer { try? FileManager.default.removeItem(at: base) }
            try source.write(to: file, atomically: true, encoding: .utf8)
            try helperSource.write(to: helper, atomically: true, encoding: .utf8)
            let doc: NSDocument? = await withCheckedContinuation { continuation in
                NSDocumentController.shared.openDocument(withContentsOf: file, display: true) { doc, _, _ in
                    continuation.resume(returning: doc)
                }
            }
            guard let doc, await pythonWait({ isShowing(doc) && editorText(of: doc)?.window != nil }),
                  let tab = documentTab(of: doc) else {
                report(false, "the Python test file opens")
                return
            }
            defer {
                NSDocumentController.shared.document(for: helper)?.close()
                let session = tab.model.python
                doc.updateChangeCount(.changeCleared)
                doc.close()
                report(tab.model.python == nil && session?.ready != true, "closing the file stops the server")
            }
            let editor = tab.controller
            let view = tab.container.textView
            report(tab.model.language == .python && tab.model.python == nil, "Python needs an explicit start")
            editor.startPython(URL(fileURLWithPath: path))
            guard let session = tab.model.python else { report(false, "started a Python server"); return }
            guard await pythonWait({ session.problem != nil || session.issues.contains { $0.message.contains("missing") } }),
                  let first = session.issues.first(where: { $0.message.contains("missing") }) else {
                report(false, session.problem ?? "the server reports the unknown name")
                return
            }
            let range = (source as NSString).range(of: "missing")
            editor.goTo(line: first.line, column: first.column)
            report(view.selectedRange().location == range.location && first.endColumn - first.column == range.length,
                   "diagnostics use UTF-16 columns")
            report(session.canComplete, "the server offers word completion")
            let marked = await pythonWait { (view.pythonUnderlines?.shownCount ?? 0) > 0 }
            report(marked, "the editor underlines the unknown name")

            _ = editor.replaceText(in: range, with: "another_name", actionName: "Edit")
            report(view.pythonUnderlines == nil, "an edit removes old underlines")
            let next = await pythonWait { session.issues.contains { $0.message.contains("another_name") } }
            report(next && !session.issues.contains { $0.message.contains("missing") }, "diagnostics follow unsaved edits")
            _ = editor.replaceText(in: (view.string as NSString).range(of: "another_name"), with: "42", actionName: "Fix")
            let forced = KiriTextView.forceCaretActive
            KiriTextView.forceCaretActive = true
            defer { KiriTextView.forceCaretActive = forced }
            // The click flushes the pending edit before asking for the definition.
            pythonClick("local_value", in: view)
            let local = (view.string as NSString).range(of: "local_value")
            let jumped = await pythonWait { view.selectedRange().location == local.location }
            report(jumped, "Control-click goes to a definition in the edited file")
            pythonClick("answer", in: view)
            let answer = (helperSource as NSString).range(of: "answer")
            let imported = await pythonWait {
                guard let target = NSDocumentController.shared.document(for: helper) else { return false }
                return isShowing(target) && editorText(of: target)?.selectedRange().location == answer.location
            }
            report(imported, "Control-click opens the definition in the imported file")
            let disk = try String(contentsOf: file, encoding: .utf8)
            report(disk == source, "the server leaves the file unchanged")
        } catch { report(false, error.localizedDescription) }
        report(previous == UserDefaults.standard.string(forKey: Prefs.pythonServerKey), "the test leaves the server preference alone")
    }

    private static func pythonWait(_ done: () -> Bool) async -> Bool {
        for _ in 0..<200 {
            if done() { return true }
            await settle(50)
        }
        return done()
    }

    private static func pythonClick(_ word: String, in view: KiriTextView) {
        let range = (view.string as NSString).range(of: word, options: .backwards)
        guard range.location != NSNotFound, let window = view.window, let visible = view.visibleCharacters(),
              let rect = view.rects(for: range.location..<NSMaxRange(range), near: visible).first else {
            report(false, "the reference to \(word) is visible")
            return
        }
        let point = view.convert(NSPoint(x: rect.midX, y: rect.midY), to: nil)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            if let event = NSEvent.mouseEvent(with: type, location: point, modifierFlags: .control,
                                             timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                                             context: nil, eventNumber: 0, clickCount: 1, pressure: 1) {
                window.sendEvent(event)
            }
        }
    }
}
#endif
