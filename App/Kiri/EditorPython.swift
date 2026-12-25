import AppKit
import KiriKit
import SwiftUI

/// The user starts a server for one file. Another file taking its tab
/// never inherits that permission.
@Observable final class EditorPython {
    private weak var editor: EditorController?
    private let file: URL
    private let server: PythonLanguageServer
    private var version = 1
    private var pending: Task<Void, Never>?
    private var request = 2
    private var caret: Int?
    private(set) var ready = false
    private(set) var canComplete = false
    private(set) var problem: String?
    private(set) var issues: [PythonLanguageServer.Diagnostic] = [] {
        didSet { editor?.textView?.setPythonDiagnostics(issues) }
    }

    /// The common uv and Homebrew locations. Never search the open project.
    static let installedTy: URL? = [NSHomeDirectory() + "/.local/bin/ty", "/opt/homebrew/bin/ty", "/usr/local/bin/ty"]
        .first { FileManager.default.isExecutableFile(atPath: $0) }
        .map { URL(fileURLWithPath: $0) }

    var label: String {
        if problem != nil { return "LSP !" }
        if !ready { return "LSP…" }
        return "LSP \(issues.count)"
    }

    init(editor: EditorController, file: URL, channel: any ByteChannel) {
        self.editor = editor
        self.file = file
        server = PythonLanguageServer(file: file, channel: channel)
        guard let text = snapshot() else { return }
        let folder = editor.tab?.window?.tabs.folder?.root.url
        let root = folder.flatMap {
            $0.isFileURL && file.pathComponents.starts(with: $0.pathComponents) ? $0 : nil
        } ?? file.deletingLastPathComponent()
        server.start(text: text, root: root) { [weak self] event in
            DispatchQueue.main.async { self?.receive(event) }
        }
    }

    private func snapshot() -> String? {
        guard let editor, editor.document?.fileURL == file, editor.document?.holdsText == true,
              let storage = editor.textView?.textStorage else { return nil }
        // Even a control character can occupy six bytes in the JSON string.
        guard storage.length <= 1 << 20 else {
            stop()
            problem = "Python LSP supports up to 1,048,576 UTF-16 units."
            return nil
        }
        return storage.string
    }

    func stop() {
        pending?.cancel()
        pending = nil
        server.stop()
        ready = false
        canComplete = false
        issues = []
        editor = nil
    }

    func edited() {
        guard problem == nil else { return }
        version += 1
        request += 1
        if !issues.isEmpty { issues = [] }
        caret = nil
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            if !Task.isCancelled { self?.flush() }
        }
    }

    private func flush() {
        guard pending != nil else { return }
        pending?.cancel()
        pending = nil
        if let text = snapshot() { server.change(text: text, version: version) }
    }

    func saved() {
        flush()
        if editor?.document?.fileURL == file { server.save() }
    }

    func complete() {
        flush()
        guard canComplete, let editor, let view = editor.textView, !view.carets.isOn,
              !view.hasMarkedText(), view.selectedRange().length == 0 else { return }
        let position = view.selectedRange().location
        let index = editor.currentLineIndex
        let line = index.line(at: position)
        caret = position
        request += 1
        server.complete(id: request, line: line, character: position - index.starts[line])
    }

    func definition(at position: Int) {
        flush()
        guard ready, let editor, let view = editor.textView, !view.hasMarkedText() else { return }
        let index = editor.currentLineIndex
        guard (0..<index.length).contains(position) else { return }
        let line = index.line(at: position)
        request += 1
        caret = view.selectedRange().location
        server.definition(id: request, line: line, character: position - index.starts[line])
    }

    private func showDefinition(_ target: PythonLanguageServer.Location?, in editor: EditorController) {
        guard let view = editor.textView, let window = view.window, window.firstResponder === view,
              view.selectedRange().location == caret, NSApp.keyWindow == nil || window.isKeyWindow else { return }
        guard let target else { NSSound.beep(); return }
        if target.file.standardizedFileURL.path == file.standardizedFileURL.path {
            editor.goTo(line: target.line, column: target.column)
            return
        }
        guard (try? target.file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else {
            NSSound.beep()
            return
        }
        if editor.tab?.preview == true { PreviewTabs.keep(editor.tab) }
        SidebarOpen.open(target.file, keep: true, from: window, keyboard: .editor) { shown in
            guard let shown, let destination = FrontEditor.shared.editor(in: shown)?.controller,
                  destination.document?.holdsText == true else { return }
            destination.goTo(line: target.line, column: target.column)
        }
    }

    private func receive(_ event: PythonLanguageServer.Event) {
        guard let editor, editor.document?.fileURL == file, editor.model.python === self else { return }
        switch event {
        case .ready(let completion):
            ready = true
            canComplete = completion
        case .failed(let reason):
            stop()
            problem = reason
        case .diagnostics(let version, let diagnostics):
            if version == self.version { issues = diagnostics }
        case .definition(let id, let target):
            if id == request { showDefinition(target, in: editor) }
        case .completions(let id, let words):
            guard id == request, let view = editor.textView, view.window?.isKeyWindow == true,
                  view.window?.firstResponder === view,
                  view.selectedRange().location == caret, view.selectedRange().length == 0,
                  !view.carets.isOn, !view.hasMarkedText() else { return }
            view.showPythonCompletions(words)
        }
    }
}

extension EditorController {
    func startPython(_ executable: URL) {
        guard model.language == .python, !model.palette.isOpen, let document, document.holdsText, document.remote == nil,
              let file = document.fileURL, file.isFileURL else { return }
        model.python = EditorPython(editor: self, file: file, channel: PythonLanguageServer.process(executable))
    }

    func choosePythonServer() {
        guard let window = textView?.window, let document, let file = document.fileURL else { return }
        let panel = NSOpenPanel()
        panel.message = "Choose a trusted Python language server. It will receive this file's path and unsaved text."
        panel.prompt = "Start"
        panel.resolvesAliases = false
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url, let self, self.document === document,
                  document.fileURL == file else { return }
            UserDefaults.standard.set(url.path, forKey: Prefs.pythonServerKey)
            startPython(url)
        }
    }
}

extension EditorStatusBar {
    var pythonMenu: some View {
        let session = model.python
        return HoneyStatusMenu(session?.label ?? "LSP", name: "Python language server", onFocusChange: focusChanged) {
            if let problem = session?.problem { Text(verbatim: problem) }
            if let session, session.problem == nil {
                if session.ready {
                    if session.canComplete {
                        Button("Complete Word") {
                            model.controller?.focus()
                            session.complete()
                        }
                        Divider()
                    }
                    let issues = session.issues.prefix(100)
                    if issues.isEmpty { Text("No diagnostics") }
                    ForEach(issues.indices, id: \.self) { index in
                        let issue = issues[index]
                        Button("Line \(issue.line) · \(issue.severity) · \(issue.message.prefix(250))") {
                            model.controller?.goTo(line: issue.line, column: issue.column)
                        }
                    }
                    Divider()
                }
                Button("Stop Server") { model.python = nil }
            } else {
                if let ty = EditorPython.installedTy {
                    Button("Start ty") { model.controller?.startPython(ty) }
                        .help(ty.path)
                }
                if let path = UserDefaults.standard.string(forKey: Prefs.pythonServerKey), path.hasPrefix("/"),
                   path != EditorPython.installedTy?.path {
                    Button("Start \(path)") { model.controller?.startPython(URL(fileURLWithPath: path)) }
                }
                Button("Choose Server…") { model.controller?.choosePythonServer() }
            }
        }
        .help("Python completions and diagnostics for this file")
    }
}
