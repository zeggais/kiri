import AppKit
import KiriKit
import SwiftUI

extension EditorController {
    @discardableResult
    func showPythonPackages() -> PythonPackages? {
        guard let window = textView?.window, let root = PythonProject.root(for: self) else { return nil }
        let model = PythonPackages(root: root)
        let host = NSHostingController(rootView: AppearanceRoot { PythonPackagesView(model: model) })
        host.sizingOptions = [.preferredContentSize]
        let sheet = NSWindow(contentViewController: host)
        sheet.styleMask = [.titled, .fullSizeContentView]
        sheet.titleVisibility = .hidden
        sheet.titlebarAppearsTransparent = true
        sheet.setAccessibilityLabel("Python Environment and Packages")
        model.sheet = sheet
        window.beginSheet(sheet)
        model.refresh()
        return model
    }
}

/// A sheet is bound to the project that opened it, even if another window takes focus.
@Observable final class PythonPackages {
    let root: URL
    @ObservationIgnored weak var sheet: NSWindow?
    private(set) var folder: URL?
    private(set) var packages: [PythonEnvironment.Package] = []
    private(set) var problem: String?
    private var scan: Task<Void, Never>?
    var loading: Bool { scan != nil }
    var query = ""

    init(root: URL) {
        self.root = root
        folder = PythonProject.environment(for: root)
    }

    var matches: [PythonEnvironment.Package] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return term.isEmpty ? packages : packages.filter { $0.name.localizedCaseInsensitiveContains(term) }
    }

    func choose() {
        guard let sheet else { return }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.showsHiddenFiles = true
        panel.directoryURL = root
        panel.prompt = "Attach"
        panel.message = "Choose a trusted virtual environment folder containing pyvenv.cfg. The language server may run its Python interpreter."
        panel.beginSheetModal(for: sheet) { [weak self] response in
            if response == .OK, let url = panel.url { self?.load(url) }
        }
    }

    func refresh() {
        if let folder { load(folder) }
    }

    /// Keep the previous selection until the new environment passes validation.
    func load(_ url: URL) {
        scan?.cancel()
        problem = nil
        scan = Task { [weak self] in
            let result = await Task.detached(priority: .userInitiated) {
                Result { try PythonEnvironment(folder: url) }
            }.value
            guard let self, !Task.isCancelled else { return }
            scan = nil
            switch result {
            case .success(let environment):
                if folder?.path != environment.folder.path {
                    folder = environment.folder
                    query = ""
                    PythonProject.setEnvironment(folder, for: root)
                }
                packages = environment.packages
            case .failure(let error):
                if folder?.path == url.path { packages = [] }
                problem = error.localizedDescription
            }
        }
    }

    func detach() {
        scan?.cancel()
        scan = nil
        folder = nil
        problem = nil
        query = ""
        packages = []
        PythonProject.setEnvironment(nil, for: root)
    }

    func close() {
        scan?.cancel()
        scan = nil
        if let sheet { sheet.sheetParent?.endSheet(sheet) }
    }
}

private struct PythonPackagesView: View {
    @Bindable var model: PythonPackages

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Python Environment").font(.honey(.title3, weight: .heavy))
                    path(model.root).accessibilityLabel("Project \(model.root.path)")
                }
                Spacer()
                Button(model.folder == nil ? "Attach venv…" : "Change venv…") { model.choose() }
                    .buttonStyle(.honeyGlass)
                    .disabled(model.loading)
            }
            if let folder = model.folder {
                HStack {
                    Image(systemName: "folder").foregroundStyle(Color.honeyAccentInk)
                    path(folder)
                    Spacer()
                    Button("Detach") { model.detach() }.buttonStyle(.honeyGlass)
                }
            }
            if let problem = model.problem {
                Label(problem, systemImage: "exclamationmark.circle")
                    .font(.honey(.subheadline)).foregroundStyle(Color.honeyDanger)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if model.folder != nil {
                HStack {
                    Text("Packages (\(model.packages.count))").font(.honey(.body, weight: .bold))
                    Spacer()
                    HoneySearchField("Filter packages", text: $model.query).frame(width: 210)
                    Button { model.refresh() } label: { Image(systemName: "arrow.clockwise") }
                        .buttonStyle(.honeyGlass)
                        .accessibilityLabel("Refresh packages").help("Refresh packages")
                        .disabled(model.loading)
                }
            }
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .honeyPanel(radius: .card)
            HStack {
                Spacer()
                Button("Done") { model.close() }.buttonStyle(.honeyProminent).keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 520, height: 460)
        .honeyCanvas()
        .onExitCommand { model.close() }
    }

    private func path(_ url: URL) -> some View {
        Text(verbatim: TabNames.abbreviatingHome(url.path, home: NSHomeDirectory()))
            .font(.honey(.subheadline)).foregroundStyle(Color.honeyMuted)
            .lineLimit(1).truncationMode(.middle).help(url.path).textSelection(.enabled)
    }

    @ViewBuilder private var content: some View {
        let matches = model.matches
        if model.loading {
            ProgressView("Reading packages…")
        } else if model.folder == nil {
            HoneyEmptyState(title: "No virtual environment", message: "Attach a venv to list its packages and resolve imports in this project.")
        } else if matches.isEmpty {
            Text(model.packages.isEmpty ? "No packages found" : "No matching packages")
                .font(.honey(.body)).foregroundStyle(Color.honeyMuted)
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(matches.indices, id: \.self) { index in
                        let package = matches[index]
                        HStack {
                            Text(verbatim: package.name).font(.honey(.body, weight: .semibold))
                            Spacer()
                            Text(verbatim: package.version).font(.honeyMono(size: 12)).foregroundStyle(Color.honeyMuted)
                        }
                        .accessibilityElement(children: .combine)
                        .padding(.vertical, 6)
                    }
                }
                .textSelection(.enabled)
                .padding(14)
            }
        }
    }
}
