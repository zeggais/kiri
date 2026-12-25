import KiriKit
import KiriMarkdown
import SwiftUI

/// Persisted preferences (UserDefaults keys and helpers).
enum Prefs {
    /// Light, dark or system (`HoneyTheme`); shown as "Appearance".
    static let themeKey = "theme"
    /// The color theme's id (`Honey.Theme`), e.g. "honey" or "tide".
    static let colorThemeKey = "colorTheme"
    static let motionKey = "motion"
    static let textScaleKey = "textScale"
    static let wrapLinesKey = "wrapLines"
    /// What a file indents with when nothing else decides it
    /// (`IndentStyle.stored`: 0 for tabs, else the spaces); absent means tabs.
    static let indentKey = "indent"
    static var indent: IndentStyle { IndentStyle(stored: UserDefaults.standard.integer(forKey: indentKey)) }
    static let typingAnimationsKey = "typingAnimations"
    /// The gutter marks lines changed since the last commit (View ▸ Git
    /// Changes, `EditorChanges`); absent means on.
    static let gitChangesKey = "gitChanges"
    /// Last executable chosen by the user. Each project needs an explicit start.
    static let pythonServerKey = "pythonLanguageServer"
    /// Local project root to the virtual environment chosen for it.
    static let pythonEnvironmentsKey = "pythonVirtualEnvironments"
    static var pythonEnvironments: [String: String] {
        get {
            #if DEBUG || KIRI_SELFTEST
            if SelfTest.isTestLaunch {
                let arguments = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
                return arguments[pythonEnvironmentsKey] as? [String: String] ?? [:]
            }
            #endif
            return UserDefaults.standard.dictionary(forKey: pythonEnvironmentsKey) as? [String: String] ?? [:]
        }
        set {
            #if DEBUG || KIRI_SELFTEST
            if SelfTest.isTestLaunch { SelfTest.setArgument(pythonEnvironmentsKey, plist: newValue); return }
            #endif
            UserDefaults.standard.set(newValue, forKey: pythonEnvironmentsKey)
        }
    }
    /// The editor's font family (`EditorFont`), absent for SF Mono.
    static let editorFontKey = "editorFont"
    /// How wide the folder sidebar is, in points (`SidebarWidth`): set by
    /// dragging its edge, absent until then.
    static let sidebarWidthKey = "sidebarWidth"
    /// The color of the next mark on a PDF (`MarkColor`), absent for yellow.
    static let markColorKey = "annotationColor"
    /// The size of the next text box's text, in points, absent for 14.
    static let textBoxSizeKey = "annotationTextSize"
    /// The width of the pen's lines, the last one picked (`PenWidth`).
    static let penWidthKey = "annotationPenWidth"
    /// Anonymous crash and hang reports (`Telemetry`); absent means on.
    static let crashReportsKey = "crashReports"
    /// Anonymous usage analytics (`Telemetry`); absent means on.
    static let analyticsKey = "usageAnalytics"
    /// What a preview does with pictures and media from the internet or
    /// from outside the document's folder (`PreviewExternalContent`);
    /// absent means ask.
    static let previewExternalKey = "previewExternalContent"
    /// A plain launch reopens the last file or folder (`LastOpened`);
    /// absent means on.
    static let reopenAtLaunchKey = "reopenAtLaunch"
    /// A folder opens with the subfolders that were open the last time
    /// (`FolderExpansion`); absent means on.
    static let reopenSubfoldersKey = "reopenSubfolders"
    /// What's new after an update (`WhatsNew`); absent means on.
    static let whatsNewKey = "whatsNewAfterUpdates"
    /// The version whose notes What's new last showed, or that last
    /// launched with none to show ("0.3.2").
    static let whatsNewSeenKey = "whatsNewSeenVersion"
    /// The one question for feedback (`FeedbackAsk`, `FeedbackAskPlan`): on
    /// how many days a file opened, the last of them, and that it is over.
    static let askDaysKey = "feedbackAskDays"
    static let askLastDayKey = "feedbackAskLastDay"
    static let askedKey = "feedbackAsked"

    /// Editor text size steps for ⌘+ / ⌘- (the interface keeps its size).
    static let textScales: [Double] = [0.8, 0.9, 1, 1.1, 1.25, 1.4, 1.6, 1.8, 2]

    /// (A pinch can go past the steps: from there these never go the other way.)
    static func bigger(_ s: Double) -> Double { textScales.first { $0 > s + 0.001 } ?? max(s, textScales[textScales.count - 1]) }
    static func smaller(_ s: Double) -> Double { textScales.last { $0 < s - 0.001 } ?? min(s, textScales[0]) }
}

/// Kiri ▸ Settings…, in two panes. General has six groups: Appearance
/// (the color theme, light or dark), Editor (font, text size, wrapping,
/// indentation, reopening at launch, reopening subfolders), Motion, Updates, Privacy (crash reports,
/// analytics, what previews load from elsewhere, feedback) and the
/// command line tool. Shortcuts has
/// every command's key (`ShortcutsPane`).
struct SettingsView: View {
    static let windowID = "settings"

    @AppStorage(Prefs.themeKey) private var theme = HoneyTheme.system
    @AppStorage(Prefs.colorThemeKey) private var colorTheme = Honey.Theme.honey.id
    @AppStorage(Prefs.motionKey) private var motion = HoneyMotionLevel.system
    @AppStorage(Prefs.textScaleKey) private var textScale = 1.0
    @AppStorage(Prefs.wrapLinesKey) private var wrapLines = true
    @AppStorage(Prefs.indentKey) private var indent = 0
    @AppStorage(Prefs.typingAnimationsKey) private var typingAnimations = true
    @AppStorage(Prefs.crashReportsKey) private var crashReports = true
    @AppStorage(Prefs.analyticsKey) private var analytics = true
    @AppStorage(Prefs.previewExternalKey) private var previewExternal = PreviewExternalContent.ask
    @AppStorage(Prefs.whatsNewKey) private var whatsNew = true
    @AppStorage(Prefs.reopenAtLaunchKey) private var reopenAtLaunch = true
    @AppStorage(Prefs.reopenSubfoldersKey) private var reopenSubfolders = true
    @State private var commandLineTool = CommandLineTool.shared
    @State private var editorFont = EditorFont.shared
    @State private var updater = Updater.shared
    @State private var navigation = SettingsNavigation.shared
    @State private var shortcuts = ShortcutsPaneModel.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.honeyAppearance) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduce
    /// Off for an offscreen render (`ImageRenderer` draws no scroll view).
    private let scrolls: Bool
    init(scrolls: Bool = true) { self.scrolls = scrolls }
    /// The panel's height, as laid out.
    @State private var panelHeight: CGFloat = 0

    var body: some View {
        let motion = HoneyMotion(appearance, systemReduced: reduce)
        VStack(spacing: Honey.gap) {
            HoneySegmentedPicker(SettingsPane.allCases.map { (value: $0, label: $0.rawValue) }, selection: $navigation.pane)
                .accessibilityLabel("Settings pane")
                .help("⌘1 General, ⌘2 Shortcuts")
            // Both panes stay laid out, the one not chosen hidden, so the
            // window keeps the General pane's size and nothing jumps.
            ZStack(alignment: .top) {
                fittedPanel
                    .modifier(PaneVisibility(shown: navigation.pane == .general, motion: motion))
                ShortcutsPane(height: min(panelHeight, Self.tallestPanel))
                    .modifier(PaneVisibility(shown: navigation.pane == .shortcuts, motion: motion))
            }
        }
        .animation(motion.quick, value: navigation.pane)
        .onAppear {
            Telemetry.screen("Settings")
            shortcuts.appeared()
            if navigation.pane == .shortcuts { shortcuts.focusSearch() }
        }
        .onDisappear { shortcuts.disappeared() }
        .onChange(of: navigation.pane) { _, pane in
            Telemetry.screen(pane == .general ? "Settings" : "Settings Shortcuts")
            shortcuts.cancel()
            // The keyboard goes where the pane is used from: the search.
            // Back in General nothing has it, as when the window opens.
            if pane == .shortcuts {
                shortcuts.focusSearch()
            } else if let window = NSApp.windows.first(where: { $0.identifier?.rawValue == Self.windowID }) {
                window.makeFirstResponder(nil)
            }
        }
        .padding([.horizontal, .bottom], Honey.gap)
        .honeyCanvas()
        .escapeCloses {
            // A search clears first, as in Keyboard Shortcuts.
            if navigation.pane == .shortcuts, !shortcuts.query.isEmpty { shortcuts.query = "" } else { dismiss() }
        }
            // Honey on macOS (DESIGN.md §5): no title bar. The title sits on
            // the canvas in the band the hidden title bar leaves (the top
            // safe area), level with the traffic lights, the panel below it.
            .overlay {
                GeometryReader { window in
                    // Without a band (an offscreen render) there is no room for it.
                    if window.safeAreaInsets.top > 0 {
                        Text("Settings")
                            .font(.honey(.headline, weight: .heavy))
                            .accessibilityAddTraits(.isHeader)
                            .padding(.leading, 84) // the traffic lights
                            .frame(height: window.safeAreaInsets.top)
                            .offset(y: -window.safeAreaInsets.top)
                    }
                }
                .allowsHitTesting(false) // the band still drags the window
            }
    }

    /// The panel, scrolling when it is taller than the screen leaves room
    /// for (a 13" screen: the window is as tall as its content).
    @ViewBuilder private var fittedPanel: some View {
        let measured = panel.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { panelHeight = $0 }
        if scrolls, panelHeight > Self.tallestPanel {
            ScrollView(.vertical) { measured }
                .scrollBounceBehavior(.basedOnSize)
                .frame(height: Self.tallestPanel)
        } else {
            measured
        }
    }

    /// The tallest the panel may be: the screen's visible height less the
    /// hidden title bar's band, the pane picker, the gaps and some air.
    private static var tallestPanel: CGFloat {
        var screen = NSScreen.main?.visibleFrame.height ?? .infinity
        #if DEBUG || KIRI_SELFTEST
        // -KiriSettingsScreenHeight 800: as on a screen that tall.
        let forced = UserDefaults.standard.double(forKey: "KiriSettingsScreenHeight")
        if forced > 0 { screen = forced }
        #endif
        return screen - 28 - Honey.gap - 24 - (30 + Honey.gap)
    }

    private var textSizeDetail: String {
        let keys = [Keys.bigger, Keys.smaller].compactMap { $0?.glyphs }
        return keys.count == 2 ? "The text and line numbers. \(keys[0]) and \(keys[1]) change it from any window."
            : "The text and line numbers. View ▸ Bigger Text and Smaller Text change it from any window."
    }

    /// One panel, the groups on it under quiet titles with a hairline
    /// between them. (A panel for each group was tried: four edges and
    /// shadows were busier, and the window too tall for a 13" screen.)
    private var panel: some View {
        let groups: [(String, AnyView)] = [
            ("Appearance", AnyView(appearanceGroup)),
            ("Editor", AnyView(editorGroup)),
            ("Motion", AnyView(motionGroup)),
            ("Updates", AnyView(updatesGroup)),
            ("Privacy", AnyView(privacyGroup)),
            ("Command line tool", AnyView(commandLineToolRow)),
        ]
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(groups.indices, id: \.self) { i in
                if i > 0 { Rectangle().fill(Color.honeyLine).frame(height: 1).padding(.vertical, 14) }
                groupTitle(groups[i].0).padding(.bottom, 8)
                groups[i].1
            }
        }
        .padding(22)
        .frame(width: 600)
        .honeyPanel()
    }

    /// A group's title: a section label (DESIGN.md §4).
    private func groupTitle(_ title: String) -> some View {
        Text(title.localizedUppercase)
            .font(.honeySectionLabel)
            .tracking(0.7)
            .foregroundStyle(Color.honeyMuted)
            // In words as written: capitals are only how it looks.
            .accessibilityLabel(title)
            .accessibilityAddTraits(.isHeader)
    }

    private var appearanceGroup: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Theme").font(.honey(.body, weight: .bold))
                    Text("Colors for the window, the text and the Dock icon. Point at one to try it.")
                        .font(.honey(.caption)).foregroundStyle(Color.honeyMuted)
                }
                ThemePicker(chosen: colorTheme)
            }
            row("Light or dark", detail: "Follow macOS, or always light or always dark.") {
                HoneySegmentedPicker(selection: $theme).accessibilityLabel("Light or dark")
            }
        }
    }

    private var editorGroup: some View {
        VStack(alignment: .leading, spacing: 14) {
            fontRow
            row("Text size", detail: textSizeDetail) {
                HStack(spacing: 8) {
                    Button { textScale = Prefs.smaller(textScale) } label: { Label("Smaller Text", systemImage: "minus") }
                        .buttonStyle(.honeyIcon)
                    Text("\(Int((textScale * 100).rounded()))%")
                        .font(.honey(.subheadline, weight: .bold)).monospacedDigit().frame(width: 52)
                    Button { textScale = Prefs.bigger(textScale) } label: { Label("Bigger Text", systemImage: "plus") }
                        .buttonStyle(.honeyIcon)
                }
            }
            row("Wrap lines", detail: nil) {
                Toggle("Wrap lines", isOn: $wrapLines).toggleStyle(.switch).labelsHidden()
            }
            row("Indentation", detail: "For a file with no indented lines, in a language without a usual style. An .editorconfig comes first.") {
                HoneySegmentedPicker(IndentStyle.choices.map { (value: $0.stored, label: $0.choice) }, selection: $indent)
                    .accessibilityLabel("Indentation")
            }
            row("Reopen at launch", detail: "Started without a file or folder, Kiri opens the last one it showed.") {
                Toggle("Reopen the last file or folder at launch", isOn: $reopenAtLaunch).toggleStyle(.switch).labelsHidden()
            }
            row("Reopen subfolders", detail: "A folder opens with the subfolders that were open in its sidebar the last time.") {
                Toggle("Reopen the subfolders that were open in the sidebar",
                       isOn: Binding(get: { reopenSubfolders }, set: { FolderExpansion.turn(on: $0) })).toggleStyle(.switch).labelsHidden()
            }
        }
    }

    private var motionGroup: some View {
        VStack(alignment: .leading, spacing: 14) {
            row("Motion", detail: "System follows macOS. Reduced only fades.") {
                HoneySegmentedPicker(selection: $motion).accessibilityLabel("Motion")
            }
            row("Typing animations", detail: "The caret glides, lines and brackets glow. Off with Motion Off.") {
                Toggle("Typing animations", isOn: $typingAnimations).toggleStyle(.switch).labelsHidden()
                    .disabled(motion == .off)
            }
        }
    }

    /// The editor's typeface: a menu of the installed monospaced families,
    /// each in its own face, and a line of code in the chosen one at the
    /// editor's size, under it.
    private var fontRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            row("Font", detail: "The editor's typeface. The size is the text size's.") {
                Picker("Font", selection: Binding(get: { editorFont.shown }, set: { editorFont.choose($0) })) {
                    Text(EditorFont.systemName).font(Font(EditorFont.font("", size: 13))).tag("")
                    Divider()
                    ForEach(EditorFont.families, id: \.self) { family in
                        Text(family).font(Font(EditorFont.font(family, size: 13))).tag(family)
                    }
                }
                .labelsHidden()
                // (The accent itself is too light for text on paper.)
                .tint(Color.honeyAccentInk)
                .frame(width: 200)
            }
            FontSample(family: editorFont.shown, scale: textScale)
        }
    }

    /// Updates, and what Kiri shows after one.
    private var updatesGroup: some View {
        VStack(alignment: .leading, spacing: 14) {
            updatesRow
            row("What's new", detail: "After an update, the first editor shows what changed, once. Help ▸ What's New in Kiri shows it any time.") {
                Toggle("Show what's new after updates", isOn: $whatsNew).toggleStyle(.switch).labelsHidden()
            }
        }
    }

    /// Sparkle's daily check (`Updater`), a button for one now, and which
    /// version this is.
    @ViewBuilder private var updatesRow: some View {
        if updater.isAvailable {
            row("Check automatically", detail: "Once a day. A new version installs when you quit Kiri. This is \(Updater.version).") {
                HStack(spacing: 12) {
                    Button("Check Now") { updater.checkForUpdates() }.buttonStyle(.honeyGlass)
                        .disabled(!updater.canCheck)
                        .accessibilityLabel("Check for Updates")
                    Toggle("Check for updates automatically", isOn: $updater.checksAutomatically)
                        .toggleStyle(.switch).labelsHidden()
                }
            }
        } else {
            row("Check automatically", detail: "This build of Kiri (\(Updater.version)) doesn't update itself. Downloads from the releases page do.") {
                Toggle("Check for updates automatically", isOn: .constant(false))
                    .toggleStyle(.switch).labelsHidden().disabled(true)
            }
        }
    }

    /// Vaka's two switches (`Telemetry`), what a preview loads from
    /// elsewhere, where to read what Kiri sends, and the feedback window.
    private var privacyGroup: some View {
        VStack(alignment: .leading, spacing: 14) {
            row("Crash reports", detail: "When Kiri crashes or stops responding, send an anonymous report so it can be fixed.") {
                Toggle("Send crash reports", isOn: $crashReports).toggleStyle(.switch).labelsHidden()
            }
            row("Usage analytics", detail: "Anonymous counts of which features, settings and languages are used. Never file names or text.") {
                Toggle("Send usage analytics", isOn: $analytics).toggleStyle(.switch).labelsHidden()
            }
            row("Pictures from elsewhere in previews",
                detail: "Pictures and media a Markdown file loads from the internet or from outside its folder. Loading them can tell a server that you opened the file.") {
                HoneySegmentedPicker([(value: PreviewExternalContent.ask, label: "Ask"),
                                      (value: .deny, label: "Always Deny"), (value: .allow, label: "Always Allow")],
                                     selection: $previewExternal)
                    .accessibilityLabel("Pictures from elsewhere in previews")
            }
            HStack(spacing: 12) {
                // In the accent's ink with an arrow, so it reads as a link
                // to the website (plain, it looked like a label).
                Link(destination: Telemetry.privacyPage) {
                    HStack(spacing: 3) {
                        Text("What Kiri collects")
                        Image(systemName: "arrow.up.right")
                    }
                    .font(.honey(.caption, weight: .bold))
                    .foregroundStyle(Color.honeyAccentInk)
                }
                .pointerStyle(.link)
                .help(Telemetry.privacyPage.absoluteString)
                Spacer(minLength: 12)
                Button("Send Feedback…") { FeedbackWindow.show() }.buttonStyle(.honeyGlass)
            }
        }
        .onChange(of: crashReports) { Telemetry.switchesChanged() }
        .onChange(of: analytics) { Telemetry.switchesChanged() }
    }

    /// The `kiri` command: whether a terminal has it, and where; a button
    /// to install it until it is this copy's.
    @ViewBuilder private var commandLineToolRow: some View {
        switch commandLineTool.status {
        case .installed:
            row("The kiri command", detail: "Opens files and folders from a terminal. It is at \(CLIInstaller.linkPath).") {
                Label("Installed", systemImage: "checkmark")
                    .font(.honey(.subheadline, weight: .semibold)).foregroundStyle(Color.honeyMuted)
            }
        case .missing:
            row("The kiri command", detail: "Not installed. It opens files and folders from a terminal; installing links \(CLIInstaller.linkPath) to this app.") {
                installButton
            }
        case .other(let path):
            // The app the script is in, not the script.
            let app = path.hasSuffix("/Contents/Resources/kiri") ? String(path.dropLast("/Contents/Resources/kiri".count)) : path
            row("The kiri command", detail: "\(CLIInstaller.linkPath) opens another copy of Kiri (\(TabNames.abbreviatingHome(app, home: NSHomeDirectory()))). Install links it to this one.") {
                installButton
            }
        }
    }

    private var installButton: some View {
        Button("Install…") { CLIInstaller.install() }.buttonStyle(.honeyGlass)
            .accessibilityLabel("Install Command Line Tool")
    }

    private func row<C: View>(_ title: String, detail: String?, @ViewBuilder control: () -> C) -> some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.honey(.body, weight: .bold))
                if let detail {
                    Text(detail).font(.honey(.caption)).foregroundStyle(Color.honeyMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .layoutPriority(0)
            Spacer(minLength: 12)
            // Controls keep their natural size; the text column wraps instead.
            control().fixedSize().layoutPriority(1)
        }
    }
}


/// A pane shown, or hidden in place: it keeps its room, and neither the
/// pointer, the keyboard nor VoiceOver reaches it. The one coming in rises
/// a little as it fades in (a fade alone with reduced motion).
private struct PaneVisibility: ViewModifier {
    let shown: Bool
    let motion: HoneyMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || motion.reduced ? 0 : 6)
            .allowsHitTesting(shown)
            .disabled(!shown)
            .accessibilityHidden(!shown)
    }
}

/// A line of code in the editor's font, size and colors: what the text
/// will look like.
private struct FontSample: View {
    let family: String
    let scale: Double

    var body: some View {
        let font = EditorFont.font(family, size: Honey.editorFontSize * scale)
        Text(sample)
            .font(Font(font))
            .lineLimit(1)
            .truncationMode(.tail)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.honeyCurrentLine, in: RoundedRectangle(cornerRadius: Honey.Radius.small.value, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Honey.Radius.small.value, style: .continuous).strokeBorder(Color.honeyLine, lineWidth: 1))
            .accessibilityLabel("Sample in \(family.isEmpty ? "SF Mono" : family)")
    }

    /// `let greeting = "Hello, Kiri" // 0O 1lI {}`: the letters people tell
    /// fonts apart by, in the syntax colors.
    private var sample: AttributedString {
        func part(_ text: String, _ token: Honey.Token) -> AttributedString {
            var a = AttributedString(text)
            a.foregroundColor = Color.honey(token)
            return a
        }
        return part("let ", Honey.synKeyword) + part("greeting", Honey.fg) + part(" = ", Honey.synPunctuation)
            + part("\"Hello, Kiri\"", Honey.synString) + part(" // 0O 1lI {}", Honey.synComment)
    }
}

/// The color themes as swatches, each in its own colors (`ThemeSwatchArt`).
/// The pointer on a swatch, or the keyboard moved onto one, shows that
/// theme in every window (`SwatchPreview`); a click, or Space, chooses it.
struct ThemePicker: View {
    /// The theme in the settings.
    let chosen: String
    /// The theme just clicked. A test launch keeps its choice among the
    /// launch's arguments, which nothing announces, so the ring follows
    /// the click from here until the setting says something else.
    @State private var clicked: String?
    @FocusState private var focus: String?
    /// The swatch that shows it has the keyboard: only once a key has put
    /// the keyboard there. A window that opens with the keyboard on the
    /// first swatch (keyboard navigation on) must not look as if that
    /// swatch were picked out.
    @State private var keyboardShown: String?

    private var selection: String { clicked ?? chosen }

    var body: some View {
        HStack(spacing: 12) {
            ForEach(Honey.Theme.all) { theme in
                ThemeSwatch(theme: theme, selected: theme.id == selection, focused: keyboardShown == theme.id) {
                    SwatchPreview.choose(theme)
                    clicked = theme.id
                } hover: { inside in
                    SwatchPreview.pointer(inside ? theme : nil, leaving: theme)
                }
                .focused($focus, equals: theme.id)
            }
        }
        // ← and → go from swatch to swatch (with keyboard navigation on,
        // Tab reaches the first one).
        .onMoveCommand { direction in
            guard let focus, let i = Honey.Theme.all.firstIndex(where: { $0.id == focus }) else { return }
            let step = direction == .left ? -1 : direction == .right ? 1 : 0
            let j = min(max(i + step, 0), Honey.Theme.all.count - 1)
            if j != i { self.focus = Honey.Theme.all[j].id }
        }
        .onChange(of: focus) { _, id in
            let byKey = SwatchPreview.keyMovedFocus
            keyboardShown = byKey ? id : nil
            SwatchPreview.keyboard(id.map(Honey.Theme.named), byKey: byKey)
        }
        .onChange(of: chosen) { clicked = nil }
        // The window going to the back, or closing, puts the chosen theme
        // back (a pointer that was on a swatch never says it left).
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { note in
            guard (note.object as? NSWindow)?.identifier?.rawValue == SettingsView.windowID else { return }
            keyboardShown = nil
            SwatchPreview.keyboard(nil, byKey: false)
        }
        .onDisappear { SwatchPreview.reset() }
    }
}

/// What the theme swatches show in the windows: the theme under the
/// pointer, or else the one the keyboard is on, through `ThemePreview`
/// (held in memory: nothing is written); with neither, the chosen theme
/// again. Choosing goes through `ThemePreview.keep`, as Return in the
/// command palette does, so a test launch writes no saved preference.
enum SwatchPreview {
    private(set) static var pointer: Honey.Theme?
    private(set) static var keyboard: Honey.Theme?
    /// A preview of the swatches' is up: ending it must not end one that
    /// the command palette began.
    private static var showing = false

    /// The pointer came onto a swatch (`theme`), or left `leaving`. (The
    /// next swatch can say it was entered before the last says it was left.)
    static func pointer(_ theme: Honey.Theme?, leaving: Honey.Theme? = nil) {
        if theme == nil, let leaving, pointer != leaving { return }
        pointer = theme
        update()
    }

    /// The keyboard came onto a swatch, or left them. Only a key that moved
    /// it there shows the theme: a window that opens with the keyboard on
    /// a swatch, or a click that leaves it there, shows nothing.
    static func keyboard(_ theme: Honey.Theme?, byKey: Bool) {
        if theme != nil, !byKey { return }
        keyboard = theme
        update()
    }

    /// The event being handled is a key pressed in the Settings window (Tab,
    /// an arrow): not the ⌘, that opened it, which another window got.
    static var keyMovedFocus: Bool {
        guard let event = NSApp.currentEvent, event.type == .keyDown else { return false }
        return event.window?.identifier?.rawValue == SettingsView.windowID
    }

    /// A click (or Space, or VoiceOver's press) on a swatch: that theme is
    /// the setting from now on.
    static func choose(_ theme: Honey.Theme) {
        ThemePreview.shared.show(.theme(theme))
        ThemePreview.shared.keep()
        showing = false
    }

    /// Nothing is on a swatch any more.
    static func reset() {
        pointer = nil
        keyboard = nil
        update()
    }

    private static func update() {
        if let theme = pointer ?? keyboard {
            ThemePreview.shared.show(.theme(theme))
            showing = true
        } else if showing {
            ThemePreview.shared.end()
            showing = false
        }
    }
}

private struct ThemeSwatch: View {
    let theme: Honey.Theme
    let selected: Bool
    /// The keyboard is on it.
    let focused: Bool
    let action: () -> Void
    let hover: (Bool) -> Void
    @State private var hovering = false
    @Environment(\.honeyAppearance) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        let lifted = hovering || focused
        Button(action: action) {
            VStack(spacing: 7) {
                ThemeSwatchArt(theme: theme)
                    .frame(height: 60)
                    .overlay {
                        RoundedRectangle(cornerRadius: Honey.Radius.control.value + 4, style: .continuous)
                            .strokeBorder(selected ? Color.honeyFocus : lifted ? Color.honeyMuted.opacity(0.6) : .clear,
                                          lineWidth: selected ? 2.5 : 2)
                            .padding(-4)
                    }
                    .scaleEffect(lifted ? 1.04 : 1)
                Text(theme.name)
                    .font(.honey(.caption, weight: selected ? .heavy : .semibold))
                    .foregroundStyle(selected ? Color.honeyFg : Color.honeyMuted)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // Its own rings say where the keyboard is (the system's would sit
        // on top of the selected one).
        .focusEffectDisabled()
        .onHover { inside in
            hovering = inside
            hover(inside)
        }
        .animation(HoneyMotion(appearance, systemReduced: reduce).quick, value: selected)
        .animation(HoneyMotion(appearance, systemReduced: reduce).quick, value: lifted)
        .accessibilityLabel(theme.name)
        .accessibilityHint(theme.blurb)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .help(theme.blurb)
    }
}

/// A theme at a glance, in its own colors: its accent at full strength
/// over its canvas, and a corner of the editor's paper with a few lines of
/// code in its syntax colors. The light version is above the diagonal and
/// the dark one below it, so one swatch shows both.
struct ThemeSwatchArt: View {
    let theme: Honey.Theme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Honey.Radius.control.value, style: .continuous)
        ZStack {
            version(dark: false)
            version(dark: true).clipShape(BelowDiagonal())
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(Color.honeyFg.opacity(0.12), lineWidth: 1))
        .accessibilityHidden(true)
    }

    private func version(dark: Bool) -> some View {
        let high = contrast == .increased
        func c(_ t: Honey.Token) -> Color { Color(nsColor: NSColor(honeyRGB: theme[t].value(dark: dark, highContrast: high))) }
        func bar(_ t: Honey.Token, _ width: CGFloat) -> some View { Capsule().fill(c(t)).frame(width: width, height: 4) }
        return GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack(alignment: .topLeading) {
                c(Honey.canvas)
                c(Honey.accent).frame(height: h * 0.5)
                VStack(alignment: .leading, spacing: 4.5) {
                    HStack(spacing: 3) { bar(Honey.synKeyword, 10); bar(Honey.synType, 17) }
                    HStack(spacing: 3) { bar(Honey.synFunction, 15); bar(Honey.synString, 20) }
                    HStack(spacing: 3) { bar(Honey.synComment, 24) }
                }
                .padding(.leading, 7)
                .padding(.top, 7)
                .frame(width: w * 0.82, height: h * 0.64, alignment: .topLeading)
                .background(c(Honey.surface), in: UnevenRoundedRectangle(topLeadingRadius: 6, style: .continuous))
                .offset(x: w * 0.18, y: h * 0.36)
            }
        }
    }
}

/// The half of a rectangle below the line from its bottom-left corner to
/// its top-right one.
nonisolated private struct BelowDiagonal: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            p.closeSubpath()
        }
    }
}
