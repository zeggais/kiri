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
            guard let underlines = view.pythonUnderlines, let rect = pythonRect("missing", in: view),
                  let clean = pythonRect("local_value", in: view) else {
                report(false, "the underlined and adjacent names are visible")
                return
            }
            let point = NSPoint(x: rect.midX, y: rect.midY)
            let stroke = NSPoint(x: rect.midX, y: rect.maxY - EditorEffects.caretWidth / 2)
            let tip = underlines.toolTip(at: point)
            let matching = session.issues.filter {
                $0.line == first.line && $0.column == first.column && $0.endLine == first.endLine && $0.endColumn == first.endColumn
            }
            let messages = Set(matching.map { "\($0.severity) · \($0.message)" })
            report(!messages.isEmpty && messages.allSatisfy { tip?.contains($0) == true } && underlines.toolTip(at: stroke) == tip,
                   "the tooltip on the text and underline shows all diagnostics (\(messages.count))")
            report(underlines.toolTip(at: NSPoint(x: clean.midX, y: clean.midY)) == nil, "unmarked text has no diagnostic tooltip")

            let forced = KiriTextView.forceCaretActive
            KiriTextView.forceCaretActive = true
            defer { KiriTextView.forceCaretActive = forced }
            func hover(_ point: NSPoint) {
                tab.container.pointerMoved(to: tab.container.convert(point, from: view))
            }
            let start = ProcessInfo.processInfo.systemUptime
            hover(point)
            let responder = view.window?.firstResponder
            for _ in 0..<40 where underlines.shownTip == nil { await settle(10) }
            guard let tipPanel = underlines.shownTip else {
                report(false, "the diagnostic tooltip appears promptly on hover")
                return
            }
            let elapsed = Int((ProcessInfo.processInfo.systemUptime - start) * 1_000)
            let size = tipPanel.frame.size
            report(elapsed >= 100 && elapsed < 400, "the diagnostic tooltip appears promptly (\(elapsed) ms, \(size))")
            report(size.height > rect.height && size.width <= 480, "the larger tooltip stays within its width limit")
            report(tipPanel.ignoresMouseEvents && view.window?.firstResponder === responder,
                   "the tooltip leaves clicks and focus with the editor")
            if let tip, tip.count > 200 {
                report(size.height > rect.height * 2 + Honey.gap * 2, "long diagnostics wrap onto several lines")
            }
            hover(stroke)
            report(underlines.shownTip === tipPanel, "moving within a diagnostic keeps the tooltip open")
            hover(NSPoint(x: clean.midX, y: clean.midY))
            report(underlines.shownTip == nil && tipPanel.parent == nil, "leaving the diagnostic dismisses the tooltip")
            hover(point)
            _ = editor.replaceText(in: range, with: "another_name", actionName: "Edit")
            report(view.pythonUnderlines == nil && underlines.toolTip(at: point) == nil, "an edit removes old underlines and tooltips")
            let next = await pythonWait { session.issues.contains { $0.message.contains("another_name") } }
            report(next && !session.issues.contains { $0.message.contains("missing") }, "diagnostics follow unsaved edits")
            let refreshed = await pythonWait { view.pythonUnderlines?.toolTip(at: point)?.contains("another_name") == true }
            report(refreshed, "the tooltip shows the new diagnostic after an edit")
            _ = editor.replaceText(in: (view.string as NSString).range(of: "another_name"), with: "42", actionName: "Fix")
            report(underlines.shownTip == nil, "an old hover cannot reopen after an edit")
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
            if let venv = environment["KIRI_TEST_PYTHON_VENV"], venv.hasPrefix("/") {
                guard let nested = await openPython(values), let original = nested.model.python else {
                    report(false, "the nested file joins the active project")
                    return
                }
                // A new marker must not change the workspace of an already connected file on restart.
                try Data().write(to: values.deletingLastPathComponent().appendingPathComponent("pyproject.toml"))
                _ = await openPython(linkedFile)
                await pythonEnvironment(URL(fileURLWithPath: venv, isDirectory: true), tab: linked, sibling: sibling, outside: unrelated)
                let current = nested.model.python
                report(current != nil && current?.server === sibling.model.python?.server && current !== original,
                       "environment changes keep existing members in the same project")
            }
            guard let active = sibling.model.python else { report(false, "the sibling is connected"); return }
            let palette = linked.model.palette
            palette.chooseLanguage()
            palette.text = "plain text"
            palette.commit()
            report(linked.model.python == nil && active.ready, "switching away from Python disconnects only this tab")
            palette.chooseLanguage()
            palette.text = "python"
            palette.move(by: -1)
            let preview = await pythonWait { linked.model.language == .python }
            linked.controller.joinPythonProject()
            report(preview && linked.model.python == nil, "previewing Python keeps the tab disconnected")
            palette.commit()
            let rejoined = await pythonWait { linked.model.python?.ready == true }
            report(rejoined && linked.model.python?.server === active.server, "switching back to Python rejoins the active project")
            sibling.model.python?.stopProject()
            report(sibling.model.python == nil && linked.model.python == nil, "Stop Project Server disconnects all project tabs")
        } catch { report(false, error.localizedDescription) }
        report(previous == UserDefaults.standard.string(forKey: Prefs.pythonServerKey), "the test leaves the server preference alone")
    }

    private static func pythonEnvironment(_ folder: URL, tab: DocumentTab, sibling: DocumentTab, outside: DocumentTab) async {
        let view = tab.container.textView
        let source = "from kiri_venv_probe import from_venv\nfrom_venv(42)\nprint(venv_error)\n"
        _ = tab.controller.replaceText(in: NSRange(location: 0, length: (view.string as NSString).length),
                                       with: source, actionName: "Import")
        guard let old = tab.model.python, await pythonWait({ old.issues.contains { $0.message.contains("kiri_venv_probe") } }),
              let panel = tab.controller.showPythonPackages() else {
            report(false, "the package is missing before attaching the environment")
            return
        }
        defer { panel.close() }
        let shown = await pythonWait { panel.sheet?.sheetParent != nil }
        report(shown && panel.folder == nil, "the package sheet opens without an environment")
        panel.choose()
        guard await pythonWait({ panel.sheet?.attachedSheet is NSOpenPanel }),
              let picker = panel.sheet?.attachedSheet as? NSOpenPanel else {
            report(false, "Attach venv opens the folder picker")
            return
        }
        report(picker.showsHiddenFiles && picker.canChooseDirectories && !picker.canChooseFiles,
               "the environment picker accepts folders and shows hidden venvs")
        picker.cancel(nil)
        let cancelled = await pythonWait { panel.sheet?.attachedSheet == nil }
        report(cancelled && panel.folder == nil && tab.model.python === old, "cancelling the picker leaves the server alone")
        panel.load(folder)
        guard await pythonWait({ !panel.loading }), let attached = tab.model.python, attached !== old else {
            report(false, panel.problem ?? "attaching the environment restarts the server")
            return
        }
        panel.query = "VENV-Pr"
        report(panel.matches.count == 1 && panel.matches.first?.version == "2.3.4", "filtering finds the installed package and version")
        let checked = await pythonWait {
            attached.issues.contains { $0.line == 2 } && attached.issues.contains { $0.message.contains("venv_error") }
        }
        report(checked && !attached.issues.contains { $0.line == 1 } && view.string == source,
               "the server resolves the import and checks the unsaved call against the installed package")
        report(sibling.model.python?.server === attached.server && outside.model.python == nil,
               "only this project's tabs use the new environment")
        report(PythonPackages(root: panel.root).folder?.path == folder.path, "the project remembers its environment")
        panel.load(panel.root)
        let rejected = await pythonWait { !panel.loading && panel.problem != nil }
        report(rejected && panel.folder?.path == folder.path && tab.model.python === attached,
               "choosing an invalid folder keeps the attached environment")
        panel.refresh()
        let refreshed = await pythonWait { !panel.loading && panel.problem == nil }
        report(refreshed && panel.matches.count == 1 && tab.model.python === attached, "refresh keeps the filter and server")
        panel.detach()
        let missing = await pythonWait { tab.model.python?.issues.contains { $0.message.contains("kiri_venv_probe") } == true }
        report(missing && panel.packages.isEmpty && PythonProject.environment(for: panel.root) == nil,
               "detaching restores default import resolution")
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

    private static func pythonRect(_ word: String, in view: KiriTextView) -> NSRect? {
        let range = (view.string as NSString).range(of: word, options: .backwards)
        guard range.location != NSNotFound, let visible = view.visibleCharacters() else { return nil }
        return view.rects(for: range.location..<NSMaxRange(range), near: visible).first
    }

    private static func pythonClick(_ word: String, in view: KiriTextView) {
        guard let window = view.window, let rect = pythonRect(word, in: view) else {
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
