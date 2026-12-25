#if DEBUG || KIRI_SELFTEST
import AppKit
import KiriKit

extension SelfTest {
    /// -KiriPythonTest YES follows two imports with one real language server.
    static func pythonStage() async {
        let environment = ProcessInfo.processInfo.environment
        guard let path = environment["KIRI_TEST_PYTHON_SERVER"] ?? environment["KIRI_TEST_PYRIGHT"],
              path.hasPrefix("/") else {
            report(false, "KIRI_TEST_PYTHON_SERVER points to ty or pyright-langserver")
            return
        }
        let previous = UserDefaults.standard.string(forKey: Prefs.pythonServerKey)
        let base = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let project = base.appendingPathComponent("app")
        let file = project.appendingPathComponent("test file.py")
        let helper = project.appendingPathComponent("helper.py")
        let values = project.appendingPathComponent("kiri_values/__init__.py")
        let outside = base.appendingPathComponent("app_other.py")
        let alias = base.appendingPathComponent("alias")
        let linkedFile = alias.appendingPathComponent(file.lastPathComponent)
        let helperSource = "import kiri_values\nanswer = kiri_values.result + 1\nprint(helper_error)\n"
        let valuesSource = "# definition\nresult = 41\nprint(values_error)\n"
        let source = "import helper\nlocal_value = 1\nprint('🍯', missing, local_value, helper.answer)\n"
        do {
            try FileManager.default.createDirectory(at: values.deletingLastPathComponent(), withIntermediateDirectories: true)
            defer {
                // On an early return, discard only the test files that are still open.
                for url in [file, helper, values, outside, linkedFile] {
                    if let open = NSDocumentController.shared.document(for: url) {
                        open.updateChangeCount(.changeCleared)
                        open.close()
                    }
                }
                try? FileManager.default.removeItem(at: base)
            }
            try source.write(to: file, atomically: true, encoding: .utf8)
            try helperSource.write(to: helper, atomically: true, encoding: .utf8)
            try valuesSource.write(to: values, atomically: true, encoding: .utf8)
            guard let tab = await openPython(file) else {
                report(false, "the Python test file opens")
                return
            }
            let doc = tab.document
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
            guard let middle = await pythonTarget(helper, source: helperSource, name: "answer"),
                  let helperSession = middle.model.python else {
                report(false, "Control-click opens the definition in the imported file with Python active")
                return
            }
            report(helperSession.server === session.server, "Control-click opens the imported definition with the same server")
            let disk = try String(contentsOf: file, encoding: .utf8)
            report(disk == source, "the server leaves the file unchanged")

            doc.updateChangeCount(.changeCleared)
            doc.close()
            report(tab.model.python == nil && !session.ready && helperSession.ready, "closing the source keeps the imported file connected")
            // Ask for fresh diagnostics after the first tab closes.
            let helperView = middle.container.textView
            let error = (helperSource as NSString).range(of: "helper_error")
            _ = middle.controller.replaceText(in: error, with: "after_close", actionName: "Edit")
            let diagnosed = await pythonWait { helperSession.issues.contains { $0.message.contains("after_close") } }
            report(diagnosed, "diagnostics follow edits in the imported file after closing the source")
            pythonClick("result", in: helperView)
            guard let last = await pythonTarget(values, source: valuesSource, name: "result"),
                  let valuesSession = last.model.python else {
                report(false, "Control-click follows a second import after closing the source")
                return
            }
            report(valuesSession.server === session.server, "the second import uses the original server")
            middle.document.updateChangeCount(.changeCleared)
            middle.document.close()
            let finalIssue = await pythonWait { valuesSession.issues.contains { $0.message.contains("values_error") } }
            report(finalIssue && valuesSession.ready && !helperSession.ready, "the last tab still receives diagnostics")
            last.document.close()
            report(last.model.python == nil && !valuesSession.ready, "closing the final Python tab ends the project session")

            // Start again from a symlink with a sibling and an unrelated
            // Python file already open. Only the sibling should join.
            try FileManager.default.createSymbolicLink(at: alias, withDestinationURL: project)
            try source.write(to: outside, atomically: true, encoding: .utf8)
            guard let unrelated = await openPython(outside), let sibling = await openPython(helper),
                  let linked = await openPython(linkedFile) else {
                report(false, "opened the Python files for the project boundary check")
                return
            }
            report(sibling.model.python == nil && linked.model.python == nil, "reopening the project requires another explicit start")
            linked.controller.startPython(URL(fileURLWithPath: path))
            guard let restarted = linked.model.python, let joined = sibling.model.python else {
                report(false, "the existing Python tab joins the restarted server")
                return
            }
            let linkedIssue = await pythonWait { restarted.issues.contains { $0.message.contains("missing") } }
            report(linkedIssue && joined.server === restarted.server, "a symlink and an existing project tab share diagnostics support")
            report(unrelated.model.python == nil, "a matching path prefix outside the project stays disconnected")
            joined.stopProject()
            report(sibling.model.python == nil && linked.model.python == nil, "Stop Project Server disconnects all project tabs")
        } catch { report(false, error.localizedDescription) }
        report(previous == UserDefaults.standard.string(forKey: Prefs.pythonServerKey), "the test leaves the server preference alone")
    }

    private static func openPython(_ file: URL) async -> DocumentTab? {
        let doc: NSDocument? = await withCheckedContinuation { continuation in
            NSDocumentController.shared.openDocument(withContentsOf: file, display: true) { doc, _, _ in
                continuation.resume(returning: doc)
            }
        }
        guard let doc, await pythonWait({ isShowing(doc) && editorText(of: doc)?.window != nil }) else { return nil }
        return documentTab(of: doc)
    }

    private static func pythonTarget(_ file: URL, source: String, name: String) async -> DocumentTab? {
        let expected = (source as NSString).range(of: name).location
        let shown = await pythonWait {
            guard let doc = NSDocumentController.shared.document(for: file), isShowing(doc),
                  let tab = documentTab(of: doc), tab.model.python?.ready == true else { return false }
            let view = tab.container.textView
            return view.window != nil && view.selectedRange().location == expected && view.visibleCharacters() != nil
        }
        return shown ? documentTab(of: NSDocumentController.shared.document(for: file)) : nil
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
