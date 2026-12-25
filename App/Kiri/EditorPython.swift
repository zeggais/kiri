import AppKit
import KiriKit
import SwiftUI

/// A server starts only on request. Open tabs under the same root share
/// its view of unsaved changes, even when they are in different windows.
final class PythonProject {
    private static var active: [String: PythonProject] = [:]
    let root: URL
    let server: PythonLanguageServer
    private let executable: URL
    private var members: [String: EditorPython] = [:]

    private init(root: URL, executable: URL) {
        self.root = root
        self.executable = executable
        server = PythonLanguageServer(root: root, channel: PythonLanguageServer.process(executable),
                                      environment: Self.environment(for: root))
    }

    static func environment(for root: URL) -> URL? {
        guard let path = Prefs.pythonEnvironments[root.path], path.hasPrefix("/") else { return nil }
        return URL(fileURLWithPath: path, isDirectory: true)
    }

    static func setEnvironment(_ folder: URL?, for root: URL) {
        guard folder?.path != environment(for: root)?.path else { return }
        Prefs.pythonEnvironments[root.path] = folder?.path
        // ty reads the environment on initialization. Reopen this project's
        // documents from their current editor buffers, including unsaved edits.
        guard let project = active[root.path] else { return }
        let editors = project.members.values.compactMap(\.editor)
        project.stop()
        let replacement = PythonProject(root: root, executable: project.executable)
        active[root.path] = replacement
        // A moved tab or a new nested project marker can change root discovery.
        // Restart the members of the project the user chose in the sheet.
        for editor in editors { connect(editor, restarting: root) }
        if replacement.members.isEmpty { active[root.path] = nil }
    }

    static func root(for editor: EditorController) -> URL? {
        if let root = editor.model.python?.project?.root { return root }
        guard editor.model.language == .python, let doc = editor.document, doc.remote == nil,
              let file = doc.fileURL, file.isFileURL else { return nil }
        return root(for: file.resolvingSymlinksInPath(), in: editor.tab?.window)
    }

    private static func root(for file: URL, in window: NSWindow?) -> URL {
        if let window, let folder = FolderSessions.session(for: window)?.root.url, folder.isFileURL {
            let root = folder.resolvingSymlinksInPath()
            if file.pathComponents.starts(with: root.pathComponents) { return root }
        }
        let parent = file.deletingLastPathComponent()
        var folder = parent
        let markers = ["pyproject.toml", "ty.toml", "pyrightconfig.json", ".git"]
        let environments = Prefs.pythonEnvironments
        while folder.path != "/" {
            // A loose file can import a package in a subdirectory even
            // when neither directory has a project marker.
            if let project = active[folder.path] { return project.root }
            if environments[folder.path] != nil { return folder }
            if markers.contains(where: { FileManager.default.fileExists(atPath: folder.appendingPathComponent($0).path) }) {
                return folder
            }
            folder.deleteLastPathComponent()
        }
        return parent
    }

    static func connect(_ editor: EditorController, start executable: URL? = nil, restarting previousRoot: URL? = nil) {
        guard executable != nil || !active.isEmpty,
              editor.model.python == nil || editor.model.python?.problem != nil,
              editor.model.palette.committedLanguage == .python, let doc = editor.document, doc.holdsText, doc.remote == nil,
              let url = doc.fileURL, url.isFileURL else { return }
        let file = url.resolvingSymlinksInPath()
        if executable == nil, !active.values.contains(where: { file.pathComponents.starts(with: $0.root.pathComponents) }) {
            return
        }
        let root = previousRoot ?? root(for: file, in: editor.tab?.window)
        guard file.pathComponents.starts(with: root.pathComponents) else { return }
        let project: PythonProject
        if let existing = active[root.path] {
            project = existing
        } else if let executable {
            project = PythonProject(root: root, executable: executable)
            active[root.path] = project
        } else {
            return
        }
        guard project.members[file.path] == nil else { return }
        let member = EditorPython(editor: editor, documentURL: url, file: file, project: project)
        project.members[file.path] = member
        editor.model.python = member
        member.open()
    }

    func detach(_ member: EditorPython) {
        let key = member.file.path
        guard members[key] === member else { return }
        members.removeValue(forKey: key)
        server.close(file: member.file)
        if members.isEmpty { Self.active.removeValue(forKey: root.path) }
    }

    func stop() {
        for member in members.values { member.disconnect() }
    }

    func flush() {
        for member in members.values { member.flush() }
    }
}

/// One tab's text version, outstanding lookup and diagnostics.
@Observable final class EditorPython {
    fileprivate weak var editor: EditorController?
    fileprivate weak var project: PythonProject?
    // Keep the original URL for detecting renames. The server needs the
    // resolved path for both the workspace and every document in it.
    private let documentURL: URL
    fileprivate let file: URL
    let server: PythonLanguageServer
    private var version = 1
    private var pending: Task<Void, Never>?
    private var request = 2
    private var selection: NSRange?
    private(set) var ready = false
    private(set) var canComplete = false
    private(set) var canDefine = false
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

    fileprivate init(editor: EditorController, documentURL: URL, file: URL, project: PythonProject) {
        self.editor = editor
        self.documentURL = documentURL
        self.file = file
        self.project = project
        server = project.server
    }

    fileprivate func open() {
        guard let text = snapshot() else { return }
        server.open(file: file, text: text) { [weak self] event in
            DispatchQueue.main.async { self?.receive(event) }
        }
    }

    fileprivate func disconnect() {
        editor?.model.python = nil
    }

    func stopProject() { project?.stop() }

    private func snapshot() -> String? {
        guard let editor, editor.document?.fileURL == documentURL, editor.document?.holdsText == true,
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
        project?.detach(self)
        project = nil
        ready = false
        canComplete = false
        canDefine = false
        issues = []
        editor = nil
    }

    func edited() {
        guard problem == nil else { return }
        version += 1
        request += 1
        if !issues.isEmpty { issues = [] }
        selection = nil
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            if !Task.isCancelled { self?.flush() }
        }
    }

    fileprivate func flush() {
        guard pending != nil else { return }
        pending?.cancel()
        pending = nil
        if let text = snapshot() { server.change(file: file, text: text, version: version) }
    }

    func saved() {
        flush()
        if editor?.document?.fileURL == documentURL { server.save(file: file) }
    }

    func complete() {
        project?.flush()
        guard canComplete, let editor, let view = editor.textView, !view.carets.isOn,
              !view.hasMarkedText(), view.selectedRange().length == 0 else { return }
        let position = view.selectedRange().location
        let index = editor.currentLineIndex
        let line = index.line(at: position)
        selection = view.selectedRange()
        request += 1
        server.complete(file: file, id: request, line: line, character: position - index.starts[line])
    }

    func definition(at position: Int) {
        project?.flush()
        guard canDefine, let editor, let view = editor.textView, !view.hasMarkedText() else { return }
        let index = editor.currentLineIndex
        guard (0..<index.length).contains(position) else { return }
        let line = index.line(at: position)
        request += 1
        selection = view.selectedRange()
        server.definition(file: file, id: request, line: line, character: position - index.starts[line])
    }

    private func showDefinition(_ target: PythonLanguageServer.Location?, in editor: EditorController) {
        guard let view = editor.textView, let window = view.window, window.firstResponder === view,
              view.selectedRange() == selection, view.carets.several == nil, !view.hasMarkedText(),
              NSApp.keyWindow == nil || window.isKeyWindow else { return }
        guard let target else { NSSound.beep(); return }
        if target.file.resolvingSymlinksInPath().path == file.path {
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
        guard let editor, editor.document?.fileURL == documentURL, editor.model.python === self else { return }
        switch event {
        case .ready(let completion, let definition):
            ready = true
            canComplete = completion
            canDefine = definition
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
                  view.selectedRange() == selection,
                  !view.carets.isOn, !view.hasMarkedText() else { return }
            view.showPythonCompletions(words)
        }
    }
}

extension EditorController {
    func startPython(_ executable: URL) {
        guard !model.palette.isOpen else { return }
        PythonProject.connect(self, start: executable)
        guard let session = model.python, session.problem == nil else { return }
        for window in DocumentWindow.all {
            for tab in window.tabs.list { tab.controller.joinPythonProject() }
        }
    }

    func joinPythonProject() {
        PythonProject.connect(self)
    }

    func languageCommitted() {
        if model.language == .python { joinPythonProject() }
        else { model.python = nil }
    }

    /// On a rename or preview replacement the old document may be the
    /// last one keeping this server alive. Open the new one before didClose.
    func replacePythonDocument(_ replace: () -> Void) {
        let old = model.python
        let project = old?.project
        old?.project = nil
        model.python = nil
        replace()
        joinPythonProject()
        if let old { project?.detach(old) }
    }

    func choosePythonServer() {
        guard let window = textView?.window, let document, let file = document.fileURL else { return }
        let panel = NSOpenPanel()
        panel.message = "Choose a trusted server. It will receive paths and unsaved text for open Python files in this project."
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
            Button("Environment & Packages…") { model.controller?.showPythonPackages() }
            Divider()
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
                Button("Stop Project Server") { session.stopProject() }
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
        .help("Python language server for this project")
    }
}
