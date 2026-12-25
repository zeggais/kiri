import AppKit
import KiriKit
import SwiftUI

/// The menus. Every feature is in one, so the keyboard reaches all of it
/// (⌃F2 opens the menu bar), and the common ones have keys of their own.
/// Help ▸ Keyboard Shortcuts lists them; its contents live next to the keys
/// in `Shortcuts.swift`. Every item of Kiri's own has its key from
/// `Keys`, which Settings ▸ Shortcuts changes (`ShortcutStore`).
///
/// What an item acts on is the front document window (`FrontEditor`).
struct KiriCommands: Commands {
    @AppStorage(Prefs.textScaleKey) private var textScale = 1.0
    @AppStorage(Prefs.wrapLinesKey) private var wrapLines = true
    @AppStorage(Prefs.themeKey) private var theme = HoneyTheme.system
    @AppStorage(Prefs.colorThemeKey) private var colorTheme = Honey.Theme.honey.id
    @AppStorage(Prefs.motionKey) private var motion = HoneyMotionLevel.system
    @AppStorage(Prefs.typingAnimationsKey) private var typingAnimations = true
    @AppStorage(Prefs.gitChangesKey) private var gitChanges = true
    @Environment(\.openWindow) private var openWindow

    /// The palette's own menu items, which it leaves out of its list.
    /// (The titles are plain strings, so not the main actor's: the
    /// shortcut list, `ShortcutCommand.info`, reads them from anywhere.)
    nonisolated static let paletteTitle = "Command Palette…"
    nonisolated static let goToFileTitle = "Go to File…"
    /// Format ▸ Choose Language…: the language picker (⌃⌘L).
    nonisolated static let chooseLanguageTitle = "Choose Language…"
    /// The menus whose choices the palette shows while the selection is
    /// on one of them (`PaletteController.preview`): where they are in
    /// the menu bar, said once for the menus and for the palette.
    static let themeMenu = ["View", "Theme"]
    static let appearanceMenu = ["View", "Appearance"]
    static let languageMenu = ["Format", "Language"]
    /// View ▸ Split Editor, Close Split, Preview to the Side; Window ▸
    /// Move Tab to Other Side.
    nonisolated static let splitEditorTitle = "Split Editor"
    nonisolated static let closeSplitTitle = "Close Split"
    nonisolated static let previewToSideTitle = "Preview to the Side"
    nonisolated static let moveToOtherSideTitle = "Move Tab to Other Side"
    /// View ▸ Follow File (`RemoteLog`).
    nonisolated static let followFileTitle = "Follow File"
    /// View ▸ Git Blame and Show Blame for Line (`EditorBlame`).
    nonisolated static let gitBlameTitle = "Git Blame"
    nonisolated static let blameLineTitle = "Show Blame for Line"
    /// View ▸ Hex and Enable Hex Editing (`HexView`).
    nonisolated static let hexTitle = "Hex"
    nonisolated static let enableHexEditingTitle = "Enable Hex Editing…"
    /// View ▸ Annotation Bar (`AnnotateBar`).
    nonisolated static let annotationBarTitle = "Annotation Bar"
    /// View ▸ Git Changes and the items under it (`EditorChanges`).
    nonisolated static let gitChangesTitle = "Git Changes"
    nonisolated static let nextChangeTitle = "Next Change"
    nonisolated static let previousChangeTitle = "Previous Change"
    nonisolated static let showChangeTitle = "Show Change"
    nonisolated static let revertChangeTitle = "Revert Change"

    /// Edit ▸ Multi-Line Editing and the two under it (`EditorCarets`).
    nonisolated static let multiLineTitle = "Multi-Line Editing"
    nonisolated static let addCaretAboveTitle = "Add Caret Above"
    nonisolated static let addCaretBelowTitle = "Add Caret Below"

    private var editor: EditorModel? { FrontEditor.shared.editor }
    private var folder: FolderSession? { FrontEditor.shared.folder }
    private var tabs: WindowTabs? { FrontEditor.shared.tabs }
    private var document: KiriDocument? { FrontEditor.shared.document }
    private var tab: DocumentTab? { tabs?.selectedTab }
    /// The front tab shows a picture, a video, a PDF, a document or an archive: it has
    /// no text to edit.
    private var showsMedia: Bool { editor?.mediaStatus != nil }
    /// It shows its file's bytes.
    private var showsHex: Bool { editor?.hexStatus != nil }
    /// It shows lines of text, to edit or (a large file) to read.
    private var showsLines: Bool { !showsMedia && !showsHex }
    /// It shows a PDF that can be read.
    private var showsPDF: Bool { editor?.mediaStatus?.pages != nil }
    /// It shows text that can be edited: no large file, and no preview.
    private var editsText: Bool { editor != nil && showsLines && editor?.largeStatus == nil && tab?.showsTextPreview != true }

    var body: some Commands {
        // Below About Kiri, where Mac apps keep it. Off in a build that
        // can't update itself (no feed or key: see `Updater`).
        CommandGroup(after: .appInfo) {
            Button("Check for Updates…") { Updater.shared.checkForUpdates() }
                .keyboardShortcut(Keys.checkForUpdates)
                .disabled(!Updater.shared.canCheck)
        }

        CommandGroup(replacing: .appSettings) {
            // With the gear macOS gives a Settings scene's own item.
            Button("Settings…", systemImage: "gear") { openWindow(id: SettingsView.windowID) }
                .keyboardShortcut(Keys.settings)
            // Below Settings…, where apps keep such one-time setup. Settings
            // and the first-run hint offer it too, and say whether it is done.
            Button("Install Command Line Tool…") { CLIInstaller.install() }
                .keyboardShortcut(Keys.installCommandLineTool)
        }

        CommandGroup(before: .sidebar) {
            Button(folder?.sidebarVisible == false ? "Show Sidebar" : "Hide Sidebar") {
                guard let folder else { return }
                folder.sidebarVisible.toggle()
                if !folder.sidebarVisible { editor?.controller?.focus() }
            }
            .keyboardShortcut(Keys.toggleSidebar)
            .disabled(folder == nil)
            Button(editor?.sidebarHasFocus == true ? "Focus Editor" : "Focus Sidebar") {
                guard let editor else { return }
                if editor.sidebarHasFocus {
                    editor.controller?.focus()
                } else {
                    folder?.sidebarVisible = true
                    editor.sidebarFocusRequest += 1
                }
            }
            .keyboardShortcut(Keys.focusSidebar)
            .disabled(folder == nil || editor == nil)
            Button("Refresh Folder") { folder?.refresh() }
                .keyboardShortcut(Keys.refreshFolder)
                .disabled(folder == nil)
        }

        // File. Written out, since the documents are AppKit's own and no
        // SwiftUI scene brings these items: an explicit-save File menu,
        // with Revert going back to the file and no Duplicate, Rename,
        // Move To or Versions. The symbols are the ones macOS gives its
        // own items of these names.
        CommandGroup(replacing: .newItem) {
            Button("New", systemImage: "plus") { NSDocumentController.shared.newDocument(nil) }
                .keyboardShortcut(Keys.new)
            Button("New Tab") { NSDocumentController.shared.newDocument(nil) }
                .keyboardShortcut(Keys.newTab)
            Button("Open…", systemImage: "arrow.up.forward") { NSDocumentController.shared.openDocument(nil) }
                .keyboardShortcut(Keys.open)
            Button("Open Folder…") { FolderSessions.openFolderPanel() }
                .keyboardShortcut(Keys.openFolder)
            // A file or folder on a host that ssh reaches.
            Button("Open Remote…") { RemoteOpen.showPanel() }
                .keyboardShortcut(Keys.openRemote)
            // The command palette, which finds a file anywhere in the
            // window's folder, a tab or a recent file by a few letters.
            Button(Self.goToFileTitle) { editor?.palette.open() }
                .keyboardShortcut(Keys.goToFile)
                .disabled(editor == nil)
            Menu("Open Recent", systemImage: "clock") {
                // The last five files and folders, newest first: a file
                // opens in a tab, a folder in a window of its own.
                let recent = RecentDocuments.shared.latest
                // Two of a name are told apart by their folders, as tabs are.
                ForEach(Array(zip(recent, RecentDocuments.titles(recent))), id: \.0) { url, title in
                    Button(title, systemImage: url.hasDirectoryPath ? "folder" : "doc") {
                        RecentDocuments.open(url)
                    }
                }
                Divider()
                Button("Clear Menu") { NSDocumentController.shared.clearRecentDocuments(nil) }
                    .disabled(RecentDocuments.shared.urls.isEmpty)
            }
        }
        CommandGroup(replacing: .saveItem) {
            // In a document window the tab that shows; otherwise whatever
            // window has the keyboard: Settings, a panel.
            Button("Close", systemImage: "xmark") { FileAction.close() }
                .keyboardShortcut(Keys.close)
            // Every tab of the front document window, as its close button does.
            Button("Close Window", systemImage: "xmark.square") { FileAction.closeWindow() }
                .keyboardShortcut(Keys.closeWindow)
                .disabled(tabs == nil)
            Button("Close All", systemImage: "xmark.rectangle") { FileAction.closeAll() }
                .keyboardShortcut(Keys.closeAll)
            Button("Save", systemImage: "square.and.arrow.down") { document?.save(nil) }
                .keyboardShortcut(Keys.save)
                .disabled(document == nil)
            Button("Save As…", systemImage: "square.and.arrow.down.on.square") { document?.saveAs(nil) }
                .keyboardShortcut(Keys.saveAs)
                .disabled(document == nil)
            // Back to the file as it was last saved; the document asks first.
            Button("Revert to Saved", systemImage: "arrow.counterclockwise") { document?.revertToSaved(nil) }
                .keyboardShortcut(Keys.revertToSaved)
                .disabled(document?.place == nil || tabs?.dirty != true)
        }

        // Edit: Find and Transformations, written out instead of taken from
        // `TextEditingCommands`, which also brings Spelling and Grammar,
        // Substitutions and Speech: prose tools that a code editor with
        // spell checking and smart quotes off has no use for. The Find
        // items drive the front document's own find bar (`FindController`),
        // whichever has the keyboard, the editor or a field of the bar; Find…
        // and Find Next and Previous find a file instead while the folder
        // sidebar has the keyboard (`SidebarFind`). The
        // Transformations send the standard action down the responder
        // chain, as AppKit's own items do. None is ever disabled: with
        // nothing to act on, the action goes nowhere.
        CommandGroup(replacing: .textEditing) {
            Menu("Find") {
                Button("Find…") { EditAction.find(.show) }
                    .keyboardShortcut(Keys.find)
                Button("Find and Replace…") { EditAction.find(.showReplace) }
                    .keyboardShortcut(Keys.findAndReplace)
                Button("Find Next") { EditAction.find(.next) }
                    .keyboardShortcut(Keys.findNext)
                Button("Find Previous") { EditAction.find(.previous) }
                    .keyboardShortcut(Keys.findPrevious)
                Button("Use Selection for Find") { EditAction.find(.useSelection) }
                    .keyboardShortcut(Keys.useSelectionForFind)
                Button("Jump to Selection") { EditAction.jumpToSelection() }
                    .keyboardShortcut(Keys.jumpToSelection)
            }
            Menu("Transformations") {
                // With the symbols macOS gives its own Transformations items.
                Button("Make Upper Case", systemImage: "characters.uppercase") {
                    EditAction.send(#selector(NSResponder.uppercaseWord(_:)))
                }
                .keyboardShortcut(Keys.makeUpperCase)
                Button("Make Lower Case", systemImage: "characters.lowercase") {
                    EditAction.send(#selector(NSResponder.lowercaseWord(_:)))
                }
                .keyboardShortcut(Keys.makeLowerCase)
                Button("Capitalize", systemImage: "textformat.characters") {
                    EditAction.send(#selector(NSResponder.capitalizeWord(_:)))
                }
                .keyboardShortcut(Keys.capitalize)
            }
            // Several carets, a column of them or anywhere, and every key at
            // each.
            Divider()
            Toggle(Self.multiLineTitle, isOn: Binding(get: { editor?.multiLineCount != nil },
                                                      set: { _ in editor?.controller?.toggleMultiLine() }))
                .keyboardShortcut(Keys.multiLineEditing)
                .disabled(!editsText)
            Button(Self.addCaretAboveTitle) { editor?.controller?.addCaret(.above) }
                .keyboardShortcut(Keys.addCaretAbove)
                .disabled(!editsText)
            Button(Self.addCaretBelowTitle) { editor?.controller?.addCaret(.below) }
                .keyboardShortcut(Keys.addCaretBelow)
                .disabled(!editsText)
            Divider()
            // (A PDF's pages; a place in the bytes.)
            Button(showsHex ? "Go to Offset…" : showsPDF ? "Go to Page…" : "Go to Line…") { editor?.goToLine.open() }
                .keyboardShortcut(Keys.goToLine)
                .disabled(editor == nil || showsMedia && !showsPDF)
        }

        // View. The size is the editor text's (and its line numbers'), not
        // the interface's, so the items say "Text".
        CommandGroup(before: .toolbar) {
            // Every command here and in the other menus, found by a few
            // of its letters, with its key.
            Button(Self.paletteTitle) { editor?.palette.toggle() }
                .keyboardShortcut(Keys.palette)
                .disabled(editor == nil)
            Divider()
            // A picture or a PDF zooms instead.
            Button("Bigger Text") { if !EditAction.zoomMedia(.bigger) { textScale = Prefs.bigger(textScale) } }
                .keyboardShortcut(Keys.bigger)
            Button("Smaller Text") { if !EditAction.zoomMedia(.smaller) { textScale = Prefs.smaller(textScale) } }
                .keyboardShortcut(Keys.smaller)
            Button("Actual Size") { if !EditAction.zoomMedia(.actualSize) { textScale = 1 } }
                .keyboardShortcut(Keys.actualSize)
            Toggle("Wrap Lines", isOn: $wrapLines)
                .keyboardShortcut(Keys.wrapLines)
            // A Markdown file rendered, an SVG drawn, a CSV file as a table,
            // a calendar's events or a mail as it reads, or its text (the top bar's Text / Preview).
            Toggle((tab?.previewKind ?? .markdown).title, isOn: Binding(get: { tab?.showsTextPreview ?? false },
                                                     set: { tab?.setTextPreview($0) }))
                .keyboardShortcut(Keys.markdownPreview)
                .disabled(!(tab?.canPreviewText ?? false))
            // The file's bytes, whatever kind of file it is, and back.
            Toggle(Self.hexTitle, isOn: Binding(get: { document?.hex != nil }, set: { document?.setHex($0) }))
                .keyboardShortcut(Keys.hex)
                .disabled(document?.hex == nil ? document?.canShowHex != true : document?.hexOnly == true)
            Button(Self.enableHexEditingTitle) { document?.enableHexEditing() }
                .keyboardShortcut(Keys.enableHexEditing)
                .disabled(document?.hex == nil || document?.hexEditing == true)
            // A file on a host as it grows, read-only.
            Toggle(Self.followFileTitle, isOn: Binding(get: { document?.remote?.log != nil },
                                                       set: { document?.remote?.setFollowing($0) }))
                .keyboardShortcut(Keys.followFile)
                .disabled(!(document?.remote?.canFollow ?? false))
            // Who last changed each line, for a file in a git repository
            // (the top bar's button), and the caret's line's commit.
            Toggle(Self.gitBlameTitle, isOn: Binding(get: { editor?.showsBlame ?? false },
                                                     set: { editor?.controller?.blame?.setShown($0) }))
                .keyboardShortcut(Keys.gitBlame)
                .disabled(!(editor?.blameAvailable ?? false))
            Button(Self.blameLineTitle) { editor?.controller?.blame?.showCardForCaret() }
                .keyboardShortcut(Keys.blameLine)
                .disabled(!(editor?.blameAvailable ?? false))
            // Marking a PDF's text (the top bar's button).
            Toggle(Self.annotationBarTitle, isOn: Binding(get: { editor?.annotate.isOpen ?? false },
                                                          set: { _ in editor?.annotate.toggle() }))
                .keyboardShortcut(Keys.annotationBar)
                .disabled(!(editor?.annotate.available ?? false))
            // The lines changed since the last commit, marked in the gutter
            // (for every file), and from one change to the next.
            Toggle(Self.gitChangesTitle, isOn: $gitChanges)
                .keyboardShortcut(Keys.gitChanges)
            Button(Self.nextChangeTitle) { editor?.controller?.gitChanges?.goToChange(next: true) }
                .keyboardShortcut(Keys.nextChange)
                .disabled(!(editor?.hasGitChanges ?? false) || !showsLines)
            Button(Self.previousChangeTitle) { editor?.controller?.gitChanges?.goToChange(next: false) }
                .keyboardShortcut(Keys.previousChange)
                .disabled(!(editor?.hasGitChanges ?? false) || !showsLines)
            Button(Self.showChangeTitle) { editor?.controller?.gitChanges?.togglePeekAtCaret() }
                .keyboardShortcut(Keys.showChange)
                .disabled(!(editor?.hasGitChanges ?? false) || !showsLines)
            Button(Self.revertChangeTitle) { editor?.controller?.gitChanges?.revertAtCaret() }
                .keyboardShortcut(Keys.revertChange)
                .disabled(!(editor?.hasGitChanges ?? false) || !showsLines)
            Divider()
            // Side by side: two of the window's tabs, or a tab's text and
            // its preview.
            Button(tabs?.isSplit == true ? Self.closeSplitTitle : Self.splitEditorTitle) { SplitAction.splitEditor() }
                .keyboardShortcut(Keys.splitEditor)
                .disabled(tabs == nil)
            Toggle(Self.previewToSideTitle, isOn: Binding(get: { tabs?.beside == .preview },
                                                          set: { _ in SplitAction.togglePreview() }))
                .keyboardShortcut(Keys.previewToSide)
                .disabled(!(tab?.canPreviewText ?? false))
            Button("Swap Sides") { tabs?.swapSides() }
                .keyboardShortcut(Keys.swapSides)
                .disabled(tabs?.isSplit != true)
            Button("Focus Left Side") { tabs?.focus(.left) }
                .keyboardShortcut(Keys.focusLeftSide)
                .disabled(tabs?.isSplit != true)
            Button("Focus Right Side") { tabs?.focus(.right) }
                .keyboardShortcut(Keys.focusRightSide)
                .disabled(tabs?.isSplit != true)
            Divider()
            Picker(Self.themeMenu[1], selection: $colorTheme) {
                ForEach(Honey.Theme.all) { Text($0.name).tag($0.id) }
            }
            Picker(Self.appearanceMenu[1], selection: $theme) {
                ForEach(HoneyTheme.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            Picker("Motion", selection: $motion) {
                ForEach(HoneyMotionLevel.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            Toggle("Typing Animations", isOn: $typingAnimations)
                .keyboardShortcut(Keys.typingAnimations)
                .disabled(motion == .off)
            Divider()
        }

        CommandMenu(Self.languageMenu[0]) {
            // The picker with a search field; the menu below it is the
            // same choice for the menu bar (and the palette's "Language:" rows).
            Button(Self.chooseLanguageTitle) { editor?.palette.toggleLanguages() }
                .keyboardShortcut(Keys.chooseLanguage)
                .disabled(editor == nil || !showsLines)
            Picker(Self.languageMenu[1], selection: languageBinding) {
                ForEach(LanguageMenu.shared.isFilled ? Language.all : [editor?.language ?? .plainText]) { Text($0.name).tag($0) }
            }
            .disabled(editor == nil || !showsLines)
            Divider()
            Picker("Text Encoding", selection: Binding(get: { document?.encoding }, set: { if let new = $0 { document?.setEncoding(new) } })) {
                ForEach(TextEncoding.allCases, id: \.self) { Text($0.label).tag(Optional($0)) }
            }
            .disabled(document == nil)
            Toggle("Byte Order Mark", isOn: Binding(get: { document?.hasBOM ?? false }, set: { document?.setByteOrderMark($0) }))
                .keyboardShortcut(Keys.byteOrderMark)
                .disabled(!(document?.encoding.isUnicode ?? false))
            Picker("Line Endings", selection: Binding(get: { document?.lineEnding }, set: { if let new = $0 { document?.setLineEnding(new) } })) {
                ForEach(LineEnding.allCases, id: \.self) { Text($0.menuName).tag(Optional($0)) }
            }
            .disabled(document == nil)
            Divider()
            Button("Shift Right") { editor?.controller?.shiftLines(right: true) }
                .keyboardShortcut(Keys.shiftRight)
                .disabled(editor == nil || !showsLines)
            Button("Shift Left") { editor?.controller?.shiftLines(right: false) }
                .keyboardShortcut(Keys.shiftLeft)
                .disabled(editor == nil || !showsLines)
            // Off in a format that has no comments (plain text, JSON, CSV).
            Button("Toggle Comment") { editor?.controller?.toggleComment() }
                .keyboardShortcut(Keys.toggleComment)
                .disabled(editor?.language.comment == nil || !showsLines)
            Divider()
            // Marks on a PDF's text: what is selected, or, with nothing
            // selected, what is dragged over next.
            Button(MarkKind.highlight.name, systemImage: AnnotationTool.highlight.symbol) { editor?.annotate.press(.highlight) }
                .keyboardShortcut(Keys.highlightText)
                .disabled(!(editor?.annotate.available ?? false))
            Button(MarkKind.underline.name, systemImage: AnnotationTool.underline.symbol) { editor?.annotate.press(.underline) }
                .keyboardShortcut(Keys.underlineText)
                .disabled(!(editor?.annotate.available ?? false))
            Button(MarkKind.strikethrough.name, systemImage: AnnotationTool.strikethrough.symbol) { editor?.annotate.press(.strikethrough) }
                .keyboardShortcut(Keys.strikethroughText)
                .disabled(!(editor?.annotate.available ?? false))
            Button(AnnotationTool.pen.name, systemImage: AnnotationTool.pen.symbol) { editor?.annotate.press(.pen) }
                .keyboardShortcut(Keys.drawOnPage)
                .disabled(!(editor?.annotate.available ?? false))
            Button(AnnotationTool.note.name, systemImage: AnnotationTool.note.symbol) { editor?.annotate.press(.note) }
                .keyboardShortcut(Keys.addNote)
                .disabled(!(editor?.annotate.available ?? false))
            Button(AnnotationTool.text.name, systemImage: AnnotationTool.text.symbol) { editor?.annotate.press(.text) }
                .keyboardShortcut(Keys.addTextBox)
                .disabled(!(editor?.annotate.available ?? false))
        }

        // Window: Kiri draws its own tab strip, so it gets Safari's keys
        // too (macOS adds ⌃⇥ / ⌃⇧⇥ by itself).
        CommandGroup(before: .windowList) {
            Button("Select Next Tab") { tabs?.selectNext() }
                .keyboardShortcut(Keys.nextTab)
                .disabled((tabs?.items.count ?? 0) < 2)
            Button("Select Previous Tab") { tabs?.selectPrevious() }
                .keyboardShortcut(Keys.previousTab)
                .disabled((tabs?.items.count ?? 0) < 2)
            Menu("Go to Tab") {
                ForEach(1...9, id: \.self) { n in
                    Button(tabTitle(n)) { tabs?.select(position: n - 1) }
                        .keyboardShortcut(Keys.tab(n))
                        .disabled((tabs?.items.count ?? 0) < n)
                }
            }
            Divider()
            Divider()
            Button("Move Tab to New Window", systemImage: "macwindow.badge.plus") { WindowAction.moveTabToNewWindow() }
                .keyboardShortcut(Keys.moveTabToNewWindow)
                .disabled((tabs?.items.count ?? 0) < 2)
            Button(Self.moveToOtherSideTitle, systemImage: "rectangle.righthalf.inset.filled") {
                _ = tabs?.moveToOtherSide(source: .ofMenuItem)
            }
            .keyboardShortcut(Keys.moveToOtherSide)
            .disabled((tabs?.items.count ?? 0) < 2)
            Button("Merge All Windows", systemImage: "rectangle.stack") { WindowAction.mergeAllWindows() }
                .keyboardShortcut(Keys.mergeAllWindows)
                .disabled(tabs == nil || DocumentWindow.all.count < 2)
            Divider()
            Button("Bring All to Front", systemImage: "macwindow.on.rectangle") { NSApp.arrangeInFront(nil) }
                .keyboardShortcut(Keys.bringAllToFront)
        }

        // Help: there is no help book, so Kiri Help becomes the shortcuts.
        CommandGroup(replacing: .help) {
            Button("Keyboard Shortcuts") { openWindow(id: ShortcutsView.windowID) }
                .keyboardShortcut(Keys.shortcuts)
            // The `kiri` command: options and examples, piping among them.
            Button("Command Line Tool", systemImage: "terminal") { openWindow(id: CommandLineHelpView.windowID) }
                .keyboardShortcut(Keys.commandLineHelp)
            // The newest release notes in the app (`WhatsNew`).
            Button("What's New in Kiri", systemImage: "sparkles") { WhatsNew.showLatest() }
                .keyboardShortcut(Keys.whatsNew)
                .disabled(WhatsNew.latest == nil)
            Divider()
            // Through Vaka (`FeedbackWindow`, `Telemetry`), anonymous without an address.
            Button("Send Feedback…", systemImage: "bubble.left") { FeedbackWindow.show() }
                .keyboardShortcut(Keys.sendFeedback)
            // Public: a page in the browser. Writing there needs a GitHub account.
            Button("Discuss Kiri on GitHub", systemImage: "bubble.left.and.bubble.right") {
                DocumentLink.open(Self.discussionPage, from: nil)
            }
            .keyboardShortcut(Keys.discussOnGitHub)
        }
    }

    /// "What is missing in Kiri?", the discussion for ideas and requests.
    static let discussionPage = URL(string: "https://github.com/ErikHellman/kiri/discussions/77")!

    private var languageBinding: Binding<Language> {
        Binding(get: { editor?.language ?? .plainText }, set: { language in
            editor?.language = language
            if language != .python { editor?.python = nil }
        })
    }

    private func tabTitle(_ n: Int) -> String {
        guard let items = tabs?.items, items.indices.contains(n - 1) else { return "Tab \(n)" }
        return items[n - 1].title
    }
}

/// The View menu's side-by-side actions, on the front document window.
enum SplitAction {
    private static var tabs: WindowTabs? { FrontEditor.shared.tabs }

    /// ⌘\: the tab that showed before beside this one; with only one tab,
    /// Go to File opens to pick one for the side (Escape leaves the window
    /// as it was). Again: the side with the keyboard alone.
    static func splitEditor() {
        guard let tabs else { return }
        if tabs.isSplit {
            tabs.closeSplit()
        } else if !tabs.splitEditor(source: .ofMenuItem), tabs.list.count < 2 {
            FrontEditor.shared.editor?.palette.openToSide()
        }
    }

    /// ⌥⌃⌘P.
    static func togglePreview() {
        guard let tabs, !tabs.togglePreviewBeside(source: .ofMenuItem) else { return }
        NSSound.beep()
    }
}

/// The Window menu's tab actions, on the front document window.
enum WindowAction {
    static func moveTabToNewWindow() { FileAction.documentWindow?.moveTabToNewKiriWindow(nil) }
    static func mergeAllWindows() { FileAction.documentWindow?.mergeAllKiriWindows(nil) }
}

/// The File menu's actions that take more than a line.
enum FileAction {
    /// ⌘W: the tab that shows, in a document window; any other window
    /// (Settings, Keyboard Shortcuts) closes.
    static func close() {
        if let window = documentWindow {
            window.performCloseTab(nil)
        } else {
            NSApp.sendAction(#selector(NSWindow.performClose(_:)), to: nil, from: nil)
        }
    }

    /// ⇧⌘W: the front document window, every tab of it.
    static func closeWindow() {
        documentWindow?.performClose(nil)
    }

    /// The document window the File menu acts on: the key window, or in a
    /// test launch (which has none) the one the menus are told is in front.
    static var documentWindow: DocumentNSWindow? {
        if let key = NSApp.keyWindow { return key as? DocumentNSWindow }
        return FrontEditor.shared.tabs?.window
    }

    /// ⌥⌘W: every window closes. A document with unsaved changes asks
    /// first, and Cancel there keeps all the documents open.
    static func closeAll() {
        for window in NSApp.windows where window.isVisible && window.styleMask.contains(.closable) && window.canBecomeMain
            && !DocumentWindow.isDocumentWindow(window) && window.sheetParent == nil {
            window.performClose(nil)
        }
        NSDocumentController.shared.closeAllDocuments(withDelegate: nil, didCloseAllSelector: nil, contextInfo: nil)
    }
}

/// The Edit menu's actions: standard AppKit editing actions sent to whatever
/// has keyboard focus, and the find commands, which go to the front
/// document's find bar (`FrontEditor`), wherever in that window the
/// keyboard is.
enum EditAction {
    /// View ▸ Bigger Text, Smaller Text and Actual Size zoom the picture,
    /// the video or the PDF in the front tab, or an SVG file's picture in its preview;
    /// false when there isn't one.
    static func zoomMedia(_ step: MediaZoom) -> Bool {
        if let media = FrontEditor.shared.editor?.media { return media.zoom(step) }
        if let tab = FrontEditor.shared.tabs?.selectedTab, tab.isSVG, tab.showsTextPreview,
           let preview = tab.markdownPreview {
            preview.zoomPicture(step)
            return true
        }
        return false
    }

    static func send(_ action: Selector, tag: Int = 0) {
        // The find actions read which one they are from the sender's tag,
        // as they do from AppKit's own menu items.
        let sender = NSMenuItem()
        sender.tag = tag
        #if DEBUG || KIRI_SELFTEST
        let target = NSApp.keyWindow == nil ? selfTestTarget : nil
        #else
        let target: NSResponder? = nil
        #endif
        NSApp.sendAction(action, to: target, from: sender)
    }

    #if DEBUG || KIRI_SELFTEST
    /// Self-tests run in the background, where no window is key and an
    /// action without a target has nowhere to go; they name the editor here.
    static weak var selfTestTarget: NSResponder?
    #endif

    private static var editor: EditorModel? { FrontEditor.shared.editor }

    /// A find command, for the front document's find bar. While the folder
    /// sidebar has the keyboard (its rows or its find field), Find…, Find
    /// Next and Find Previous find a file or folder there instead
    /// (`SidebarFind`). In a window without an editor (Settings, Keyboard
    /// Shortcuts) the standard action goes down the responder chain
    /// instead, to whatever text has focus.
    static func find(_ action: FindController.Action) {
        if let editor, editor.sidebarHasFocus, let folder = FrontEditor.shared.folder, folder.sidebarVisible,
           folder.find.perform(action, in: FrontEditor.shared.tabs?.window) {
            return
        }
        if action == .show || action == .showReplace { Telemetry.track("find_open", ["replace": action == .showReplace]) }
        // The list of a program's symbols has a filter of its own.
        if let program = editor?.media?.program {
            if action == .show || action == .showReplace { program.find() } else { NSSound.beep() }
            return
        }
        // A picture, a video, a document or an archive has no text to find in, nor has
        // a PDF that waits for its password.
        if let editor, let status = editor.mediaStatus, status.pages == nil {
            NSSound.beep()
            return
        }
        if let editor {
            // Find works on the text: a Markdown preview shows it.
            editor.controller?.tab?.setTextPreview(false)
            editor.find.perform(action)
            return
        }
        let standard: NSTextFinder.Action? = switch action {
        case .show: .showFindInterface
        case .showReplace: .showReplaceInterface
        case .next: .nextMatch
        case .previous: .previousMatch
        case .useSelection: .setSearchString
        default: nil
        }
        if let standard { send(#selector(NSTextView.performFindPanelAction(_:)), tag: standard.rawValue) }
    }

    /// ⌘J scrolls the editor to its selection, also while the keyboard is
    /// in the find bar.
    static func jumpToSelection() {
        if let pdf = editor?.media?.pdf {
            pdf.showSelection()
        } else if let textView = editor?.controller?.textView {
            textView.centerSelectionInVisibleArea(nil)
        } else {
            send(#selector(NSText.centerSelectionInVisibleArea(_:)))
        }
    }
}
