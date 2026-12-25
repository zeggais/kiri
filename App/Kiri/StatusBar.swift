import AppKit
import KiriKit
import SwiftUI

/// The glass status capsule over the bottom of the editor panel: the
/// language, the caret's position, the indentation, the encoding and the
/// line endings.
///
/// The language opens the language picker (the palette with only the
/// languages, ⌃⌘L), the indentation, the encoding and the line endings are
/// menus and the position opens Go to Line; what can be pressed shows a
/// capsule (and a menu its chevron) on hover and keyboard focus. The bar
/// keeps its width as the caret moves (`StatusText.Reserve`), and in a panel
/// too narrow for all of it the indentation goes first, then the save
/// format, then the language.
///
/// Changes move the way the rest of the app does: an item that comes or
/// goes (multi-line editing, a picture's details in place of the text's)
/// scales and fades in or out while the capsule takes up or gives back the
/// width on the Honey spring, and a value that changes rolls its digits
/// (the position, a count, a zoom) or fades to the new one. With reduced
/// motion all of it fades; with Motion off it simply changes.
struct EditorStatusBar: View {
    @Bindable var model: EditorModel
    let document: KiriDocument
    let encoding: Binding<TextEncoding>
    let lineEnding: Binding<LineEnding>
    let byteOrderMark: Binding<Bool>
    /// Draws that item as hovered or focused, for pictures.
    var showing: (item: Item, as: HoneyStatusHighlight)?
    /// It stays at rest: the other side of a split window, without the
    /// keyboard.
    var quiet = false
    @Environment(\.honeyAppearance) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast

    enum Item: Hashable, CaseIterable {
        case language, position, indent, encoding, lineEnding
    }

    /// From the bottom of the editor panel to the capsule, and the least
    /// it keeps to the panel's sides.
    static let bottomPadding: CGFloat = 8
    static let sideMargin: CGFloat = 8

    private var motion: HoneyMotion { HoneyMotion(appearance, systemReduced: reduceMotion) }

    /// An item that comes or goes: scales and fades, or only fades with
    /// reduced motion (the shortcuts pane's chips).
    private var arrive: AnyTransition { motion.reduced ? .opacity : .scale(scale: 0.9).combined(with: .opacity) }

    /// A value with digits rolls them to the new one; a fade with reduced
    /// motion.
    private var rolling: ContentTransition {
        reduceMotion || appearance.motion != .full && appearance.motion != .system ? .opacity : .numericText()
    }

    /// What the bar's layout depends on: the items it shows and the values
    /// that may take another width. (Not the caret's position, which keeps
    /// its room.)
    private struct Arrangement: Equatable {
        var language: String
        var multiLine: Int?
        var indent: String
        var encoding: String
        var lineEnding: String
        var media: String?
        var large: Bool?
        var log: [String]?
        var table: TableStatus?
        var hex: String?
    }

    private var arrangement: Arrangement {
        Arrangement(language: model.language.name, multiLine: model.multiLineCount, indent: model.indentation.style.label,
               encoding: encodingLabel, lineEnding: document.lineEnding.label,
               media: model.mediaStatus?.text, large: model.largeStatus.map { $0.counting == nil },
               log: log.map { [logState($0), logAction($0)?.title ?? ""] }, table: model.tableStatus, hex: model.hexStatus?.state)
    }

    var body: some View {
        // At rest while the person types or scrolls (it still takes
        // clicks). Not with reduced motion, and not for someone who asked
        // for more contrast.
        let resting = StatusBarRest.opacity(resting: model.statusRest.isResting || quiet, reducedMotion: motion.reduced,
                                            increasedContrast: contrast == .increased) < 1
        ViewThatFits(in: .horizontal) {
            bar(Set(Item.allCases), resting)
            bar([.language, .position, .encoding, .lineEnding], resting)
            bar([.language, .position], resting)
            bar([.position], resting)
        }
        // Values that change fade to the new one, unless they roll.
        .contentTransition(.opacity)
        // Items that come or go, and values of another width: the capsule
        // takes up or gives back the room on the spring.
        .animation(motion.shape, value: arrangement)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { model.statusRest.barWidth = $0 }
        // The pointer on the bar itself brings it back too (the editor's
        // tracking area sees it coming, 40 pt out).
        .onHover { if $0 { model.statusRest.pointerOnBar() } }
        .padding(.horizontal, Self.sideMargin)
        .padding(.bottom, Self.bottomPadding)
        .animation(resting ? motion.medium : motion.quick, value: resting)
    }

    private func bar(_ items: Set<Item>, _ resting: Bool) -> some View {
        HoneyStatusBar(resting: resting) {
            if let hex = model.hexStatus {
                // The bytes: where the caret is, and whether they can be changed.
                hexPosition(hex).transition(arrive)
                if items.contains(.encoding) { hexState(hex).transition(arrive) }
                if !hex.isEditing, items.contains(.language) {
                    HoneyStatusButton("Enable Editing", tone: .accent, onFocusChange: focusChanged) { document.enableHexEditing() }
                        .help("Type over the bytes of this file")
                        .transition(arrive)
                }
            } else if let media = model.mediaStatus {
                // A picture, a video, a PDF, a document or an archive: what it is, and no more.
                mediaFile(media).transition(arrive)
            } else if let large = model.largeStatus {
                // A large file: where the caret is, and the file itself.
                position.transition(arrive)
                if let log {
                    if items.contains(.encoding) { followed(log, large).transition(arrive) }
                    if let action = logAction(log) {
                        HoneyStatusButton(action.title, tone: .accent, onFocusChange: focusChanged, action: action.run)
                            .help(action.help)
                            .transition(arrive)
                    }
                } else if items.contains(.encoding) {
                    largeFile(large).transition(arrive)
                }
            } else if let table = model.tableStatus {
                // A CSV file as a table: how it is read, and its rows.
                if items.contains(.language) { language.transition(arrive) }
                if items.contains(.encoding) { separatorMenu(table).transition(arrive) }
                tableRows(table).transition(arrive)
                if table.total != nil {
                    HoneyStatusButton("Clear Filters", tone: .accent, onFocusChange: focusChanged) {
                        model.controller?.tab?.tablePreview?.clearFilters()
                    }
                    .help("Show all rows")
                    .transition(arrive)
                }
            } else {
                if items.contains(.language) { language.transition(arrive) }
                position.transition(arrive)
                if let lines = model.multiLineCount { multiLine(lines).transition(arrive) }
                if model.language == .python, document.place?.isFileURL == true, document.remote == nil {
                    pythonMenu.transition(arrive)
                }
                if items.contains(.indent) { indent.transition(arrive) }
                if items.contains(.encoding) { encodingMenu.transition(arrive) }
                if items.contains(.lineEnding) { lineEndingMenu.transition(arrive) }
            }
        }
    }

    /// What stands between the cells, and whether the first row names the
    /// columns: for this tab, while it is open. The file stays as it is.
    private func separatorMenu(_ status: TableStatus) -> some View {
        let table = model.controller?.tab?.tablePreview
        return HoneyStatusMenu(status.separator.name, name: "Separator", onFocusChange: focusChanged) {
            Picker("Separator", selection: Binding(get: { status.separator }, set: { table?.setSeparator($0) })) {
                ForEach(CSVTable.Separator.allCases, id: \.self) { Text($0.name).tag($0) }
            }
            .pickerStyle(.inline)
            Toggle("First Row Is Header", isOn: Binding(get: { status.hasHeader }, set: { table?.setHasHeader($0) }))
        }
        .help("What separates the cells, and whether the first row is the header")
    }

    /// "1,204 rows", or "499 of 1,204 rows" while a filter is on.
    private func tableRows(_ status: TableStatus) -> some View {
        HoneyStatusItem(status.rowsText, systemImage: "tablecells")
            .contentTransition(rolling)
            .help("The table is for reading. Switch to the text to change it")
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(status.rowsText)
            .accessibilityAddTraits(.isStaticText)
    }

    /// "0x1F0 (496)", which opens Go to Offset.
    private func hexPosition(_ status: HexStatus) -> some View {
        let last = max(0, status.size - 1)
        return HoneyStatusButton(status.position, systemImage: "text.cursor",
                                 reserving: status.selected == 0 ? [HexStatus(offset: last, selected: 0, size: 0, isEditing: false).position] : [],
                                 onFocusChange: focusChanged) {
            model.goToLine.open()
        }
        .contentTransition(rolling)
        .animation(motion.quick, value: status.position)
        .help(Keys.help("Go to Offset", .goToLine))
        .accessibilityLabel("Go to Offset")
        .accessibilityValue(status.position)
    }

    private func hexState(_ status: HexStatus) -> some View {
        HoneyStatusItem(status.state, systemImage: status.isEditing ? "pencil" : "lock")
            .help(status.isEditing ? "What you type goes over the bytes that are there" : "The bytes can be read and searched")
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(status.state.replacingOccurrences(of: " · ", with: ", "))
            .accessibilityAddTraits(.isStaticText)
    }

    /// "Read-only · 3.7 GB", and how far the line count has got while it
    /// is still under way.
    private func largeFile(_ status: LargeFileStatus) -> some View {
        let counting = status.counting.map { "Counting lines \(Int($0 * 100))%" }
        let text = ["Read-only", status.size, counting].compactMap { $0 }.joined(separator: " · ")
        // While counting, room for "100%" so the bar keeps its width.
        let widest = status.counting == nil ? [] : [["Read-only", status.size, "Counting lines 100%"].joined(separator: " · ")]
        return HoneyStatusItem(text, systemImage: "lock", reserving: widest)
            .contentTransition(rolling)
            .help("Large files open read-only, for reading and searching")
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text)
            .accessibilityAddTraits(.isStaticText)
    }

    /// The file on a host that this tab follows.
    private var log: RemoteLog? { document.remote?.log }

    private func logState(_ log: RemoteLog) -> String {
        if log.progress != nil { return "Loading" }
        return if case .lost = log.state { "Not connected" } else { "Following" }
    }

    /// "Read-only · Last 10 MB of 3.7 GB · Following".
    private func followed(_ log: RemoteLog, _ status: LargeFileStatus) -> some View {
        let total = ByteCountFormatter.string(fromByteCount: Int64(log.size), countStyle: .file)
        let size = log.isWhole ? status.size : "Last \(status.size) of \(total)"
        func text(_ percent: Int?) -> String { ["Read-only", size, percent.map { "Loading \($0)%" } ?? logState(log)].joined(separator: " · ") }
        let now = text(log.progress.map { Int($0 * 100) })
        var help = "The file shows as it grows on \(document.remote?.host.shortName ?? "the host")"
        if case .lost(let why) = log.state { help = why }
        return HoneyStatusItem(now, systemImage: "lock", reserving: log.progress == nil ? [] : [text(100)])
            .contentTransition(rolling)
            .help(help)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(now)
            .accessibilityAddTraits(.isStaticText)
    }

    /// What can be done about a log: load all of it, give that up, or
    /// connect again.
    private func logAction(_ log: RemoteLog) -> (title: String, help: String, run: () -> Void)? {
        if log.progress != nil { return ("Cancel", "Stop loading, and keep the end of the file", { log.giveUp() }) }
        if case .lost = log.state { return ("Try Again", "Connect to the host and follow the file again", { log.startAgain() }) }
        return log.isWhole ? nil : ("Load Whole File", "Copy all of the file to this Mac, and go on following it", { log.start(whole: true) })
    }

    /// "PNG · 1920 × 1080 · 100% · 2.4 MB", "PDF · Page 3 of 12 · 2.4 MB".
    private func mediaFile(_ status: MediaStatus) -> some View {
        HoneyStatusItem(status.text, systemImage: status.symbol, reserving: status.widest.map { [$0] } ?? [])
            .contentTransition(rolling)
            .help(status.help)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(status.text.replacingOccurrences(of: " · ", with: ", "))
            .accessibilityAddTraits(.isStaticText)
    }

    private func highlight(_ item: Item) -> HoneyStatusHighlight? {
        #if DEBUG || KIRI_SELFTEST
        // Screenshot helper: -KiriStatusShow encoding:hover (or language,
        // position, indent, lineEnding; hover or focus) draws that item so.
        if showing == nil, let wanted = UserDefaults.standard.string(forKey: "KiriStatusShow")?.split(separator: ":"), wanted.count == 2 {
            let items: [String: Item] = ["language": .language, "position": .position, "indent": .indent, "encoding": .encoding, "lineEnding": .lineEnding]
            return items[String(wanted[0])] == item ? (wanted[1] == "focus" ? .focus : .hover) : nil
        }
        #endif
        return showing?.item == item ? showing?.as : nil
    }

    /// The bar stays solid while the keyboard is on one of its items.
    func focusChanged(_ focused: Bool) { model.statusRest.focusChanged(inside: focused) }

    /// The language picker: a field to search in and the languages under
    /// it, over the top of the editor (`PaletteController.chooseLanguage`).
    private var language: some View {
        HoneyStatusButton(model.language.name, tone: .accent, chevron: true, showing: highlight(.language),
                          onFocusChange: focusChanged) {
            model.palette.toggleLanguages()
        }
        .help(Keys.help("Language", .chooseLanguage))
        .accessibilityLabel("Language")
        .accessibilityValue(model.language.name)
        .accessibilityHint("Opens the language picker, to search for a language")
    }

    private var position: some View {
        let text = StatusText.position(line: model.line, column: model.column, selected: model.selectedLength)
        // The same as Edit ▸ Go to Line…
        return HoneyStatusButton(text, systemImage: "text.cursor", reserving: model.positionReserve.texts,
                                 showing: highlight(.position), onFocusChange: focusChanged) {
            model.goToLine.open()
        }
        // Digits roll to their new values (a fade with Reduce Motion).
        .contentTransition(rolling)
        .animation(motion.quick, value: text)
        .help(Keys.help("Go to Line", .goToLine))
        .accessibilityLabel("Go to Line")
        .accessibilityValue(StatusText.spokenPosition(line: model.line, lineCount: model.lineCount, column: model.column,
                                                      selected: model.selectedLength))
    }

    /// Multi-line editing is on, with a caret on that many lines. A press
    /// turns it off.
    private func multiLine(_ lines: Int) -> some View {
        HoneyStatusButton(StatusText.multiLine(lines: lines), tone: .accent, onFocusChange: focusChanged) {
            model.controller?.textView?.carets.end()
            model.controller?.focus()
        }
        // "2 lines" to "3 lines": the count rolls.
        .contentTransition(rolling)
        .help(Keys.help("Back to one caret", .multiLineEditing))
        .accessibilityLabel(StatusText.spokenMultiLine(lines: lines))
        .accessibilityHint("Turns multi-line editing off")
    }

    private var indent: some View {
        let known = model.indentation
        // (The room of the widest: the text can change it by itself.)
        return HoneyStatusMenu(known.style.label, name: "Indentation", reserving: [IndentStyle.widestLabel],
                               showing: highlight(.indent), onFocusChange: focusChanged) {
            Picker("Indentation", selection: Binding(get: { model.indentation.picked }, set: { model.indentation.picked = $0 })) {
                Text("Automatic (\(known.automatic.choice))").tag(IndentStyle?.none)
                ForEach(IndentStyle.choices, id: \.self) { Text($0.choice).tag(IndentStyle?.some($0)) }
            }
            .pickerStyle(.inline)
        }
        .help("What Tab and Shift-Tab indent with (\(known.source)). The text stays as it is")
    }

    /// "UTF-8 BOM".
    private var encodingLabel: String {
        document.encoding.label + (document.hasBOM && document.encoding.isUnicode ? " BOM" : "")
    }

    private var encodingMenu: some View {
        HoneyStatusMenu(encodingLabel, name: "Encoding", showing: highlight(.encoding), onFocusChange: focusChanged) {
            Picker("Encoding", selection: encoding) {
                ForEach(TextEncoding.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            .pickerStyle(.inline)
            Toggle("Byte Order Mark", isOn: byteOrderMark).disabled(!document.encoding.isUnicode)
        }
        .help("Text encoding used when saving")
    }

    private var lineEndingMenu: some View {
        HoneyStatusMenu(document.lineEnding.label, name: "Line endings", showing: highlight(.lineEnding),
                        onFocusChange: focusChanged) {
            Picker("Line Endings", selection: lineEnding) {
                ForEach(LineEnding.allCases, id: \.self) { Text($0.menuName).tag($0) }
            }
            .pickerStyle(.inline)
        }
        .help("Line endings used when saving")
    }
}

/// The status bar at rest. It floats over the bottom lines of the text, so
/// while the person types or scrolls it fades to about a third, and comes
/// back after a pause, when the pointer moves near it, when the keyboard
/// goes to one of its items or when a menu opens. With reduced motion it
/// doesn't fade at all (`opacity(resting:reducedMotion:)`).
///
/// Driven from AppKit (the text view's edits, the scroll view, a tracking
/// area), so it is right whether or not SwiftUI is drawing the window.
@Observable final class StatusBarRest {
    static let restingOpacity = Honey.restOpacity
    /// How long after the last key or scroll the bar comes back.
    static let pause = 1.0
    /// How near the pointer has to come to bring it back at once.
    static let reach: CGFloat = 40

    private(set) var isResting = false

    /// The capsule's width as last laid out, for telling how near the
    /// pointer is.
    @ObservationIgnored var barWidth: CGFloat = 340
    @ObservationIgnored private var focusedItems = 0
    @ObservationIgnored private var menuOpen = false
    @ObservationIgnored private var lastActivity = ContinuousClock.now
    @ObservationIgnored private var waiting = false
    @ObservationIgnored nonisolated(unsafe) private var observers: [NSObjectProtocol] = []

    deinit { observers.forEach(NotificationCenter.default.removeObserver) }

    /// What the bar is drawn with. It doesn't fade with reduced motion,
    /// nor for someone who asked for more contrast.
    static func opacity(resting: Bool, reducedMotion: Bool, increasedContrast: Bool) -> Double {
        resting && !reducedMotion && !increasedContrast ? restingOpacity : 1
    }

    /// The person typed or scrolled.
    func activity() {
        observeMenus()
        guard focusedItems == 0, !menuOpen else { return }
        lastActivity = .now
        if !isResting { isResting = true }
        guard !waiting else { return }
        waiting = true
        check(after: Self.pause)
    }

    /// The pointer moved over the editor panel: `point` from the panel's
    /// bottom left corner, the panel `size` large. Only a pointer that
    /// moves brings the bar back; one left lying near it doesn't keep it
    /// solid through the typing that follows.
    func pointerMoved(to point: CGPoint, in size: CGSize) {
        guard isResting else { return }
        let bar = CGRect(x: (size.width - barWidth) / 2, y: EditorStatusBar.bottomPadding, width: barWidth,
                         height: HoneyStatusMetrics.barHeight)
        if bar.insetBy(dx: -Self.reach, dy: -Self.reach).contains(point) { comeBack() }
    }

    func pointerOnBar() { comeBack() }

    /// The keyboard went to one of the bar's items, or left it.
    func focusChanged(inside: Bool) {
        focusedItems = max(0, focusedItems + (inside ? 1 : -1))
        if focusedItems > 0 { comeBack() }
    }

    private func comeBack() {
        if isResting { isResting = false }
    }

    private func check(after delay: Double) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self else { return }
            let idle = ContinuousClock.now - self.lastActivity
            let left = Self.pause - Double(idle.components.seconds) - Double(idle.components.attoseconds) / 1e18
            if left > 0.01, self.isResting {
                self.check(after: left)
            } else {
                self.waiting = false
                self.comeBack()
            }
        }
    }

    /// A menu that is open (one of the bar's, or any other) keeps the bar
    /// solid. Watched from the first key or scroll on: a model that never
    /// rests has nothing to watch for.
    private func observeMenus() {
        guard observers.isEmpty else { return }
        for (name, open) in [(NSMenu.didBeginTrackingNotification, true), (NSMenu.didEndTrackingNotification, false)] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.menuOpen = open
                    if open { self?.comeBack() }
                }
            })
        }
    }
}
