import AppKit
import KiriKit
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    static let kiriMarkdown = UTType(importedAs: "net.daringfireball.markdown", conformingTo: .plainText)
}

/// A text document. The text itself lives in the editor's NSTextStorage while
/// a window is open (so typing never round-trips through SwiftUI); the
/// editor pushes a copy here after each edit, and the document writes that.
///
/// A plain `NSDocument`, not one of SwiftUI's: a `DocumentGroup` document
/// autosaves in place and has no switch for it, and Kiri saves only when
/// asked. The file changes on Save (⌘S, the Save button, Save As) and at no
/// other time. What isn't saved yet is kept for a crash in a recovery copy
/// that AppKit writes a few seconds after an edit (`autosavingDelay`),
/// reopens at the next launch and deletes on Save, Revert and close.
///
/// AppKit finds the class by this name (`NSDocumentClass` in `project.yml`).
@objc(KiriDocument) @Observable final class KiriDocument: NSDocument {
    /// The file as read.
    private(set) var file = TextFile()
    /// Encoding and line ending to save with; the status bar and the Format
    /// menu change them (`change`).
    private(set) var encoding = TextEncoding.utf8
    private(set) var lineEnding = LineEnding.lf
    private(set) var hasBOM = false
    /// The latest text from the editor.
    @ObservationIgnored var text = ""
    /// Where the document's file is, nil until it has one. Follows Save As
    /// and a move in Finder (`fileURL` itself tells nobody).
    private(set) var location: URL?
    /// Where the document is and how it is doing there, when it is a file on
    /// a host (`KiriDocument+Remote.swift`). It has no `fileURL` then.
    var remote: RemoteFile?
    /// What the document is told apart by: its file, or its place on a host
    /// (`RemoteLocation.url`). Nil for an untitled one.
    var place: URL? { remote?.location.url ?? location }
    /// The text of a remote file has been here.
    @ObservationIgnored var remoteWasLoaded = false
    /// The editor that shows this document: a Revert reads the file into
    /// the same document, and the editor has to show it.
    @ObservationIgnored weak var editor: EditorController?

    /// The file changes when the person saves, never by itself.
    override nonisolated class var autosavesInPlace: Bool { false }
    /// No Versions browser: Revert goes back to the file.
    override nonisolated class var preservesVersions: Bool { false }

    // Reading and writing stay on the main thread, where the text is.
    override nonisolated class func canConcurrentlyReadDocuments(ofType typeName: String) -> Bool { false }
    override func canAsynchronouslyWrite(to url: URL, ofType typeName: String,
                                         for saveOperation: NSDocument.SaveOperationType) -> Bool { false }

    // Kiri reads and writes any file that holds text, whatever the system
    // calls its type: a `.toml`, a `Makefile` or a dotfile saves in place
    // like a `.txt` does, instead of being sent to Save As as a type the
    // app "can't write".
    override nonisolated class func isNativeType(_ type: String) -> Bool { true }
    override nonisolated func writableTypes(for saveOperation: NSDocument.SaveOperationType) -> [String] {
        [fileType ?? UTType.plainText.identifier]
    }

    /// A file keeps the name it has. AppKit would otherwise give a saved
    /// file its type's extension: `Makefile` would come back as
    /// `Makefile.make`.
    override nonisolated func fileNameExtension(forType typeName: String, saveOperation: NSDocument.SaveOperationType) -> String? {
        // (The recovery copy of a document that has no name yet is a .txt.)
        fileURL == nil && MainActor.assumeIsolated({ remote == nil }) && saveOperation == .autosaveElsewhereOperation ? MainActor.assumeIsolated { pdf == nil ? "txt" : "pdf" } : nil
    }

    override init() {
        super.init()
    }

    /// A new document that starts with text in it (`kiri -`).
    convenience init(text: String) {
        self.init()
        fileType = UTType.plainText.identifier
        take(TextFile(text: text))
    }

    /// Opens a new untitled document with `text` in it, in a tab like any
    /// other. It is not edited: closing piped text asks nothing.
    static func openUntitled(text: String) -> KiriDocument {
        let document = KiriDocument(text: text)
        NSDocumentController.shared.addDocument(document)
        document.makeWindowControllers()
        document.showWindows()
        return document
    }

    // MARK: Large files

    /// Files at least this large (50 MB) open in the read-only viewer
    /// (`LargeFileView`), after asking: the editor would hold the whole
    /// text in memory, several times over.
    static var largeFileThreshold: Int {
        #if DEBUG || KIRI_SELFTEST
        if let limit = largeFileThresholdForTests { return limit }
        #endif
        // (Measured on a release build: the editor shows a 10 MB file as
        // quickly as a 1 MB one, a 50 MB one in 1.3 s, 100 MB in 2.2 s
        // with 550 MB of memory, 500 MB in 9.4 s with 2.3 GB.)
        return 50 << 20
    }
    #if DEBUG || KIRI_SELFTEST
    /// A smaller limit for a self-test.
    static var largeFileThresholdForTests: Int?
    #endif

    /// The file, when it opened read-only for being too large for the
    /// editor. `text` is empty then, and nothing saves.
    private(set) var largeFile: LargeFile?
    /// The document is a large file, shown read-only: no editor, no
    /// syntax colors, no animations of its text, and no saving.
    var isLargeFile: Bool { largeFile != nil }
    /// The viewer that shows it, while a tab does.
    @ObservationIgnored weak var largeViewer: LargeFileViewer?

    /// The viewer opened the file again (it got shorter on disk).
    func largeFileReopened(_ new: LargeFile) { largeFile = new }

    /// The copy of a file on a host that is followed (`RemoteLog`) shows in
    /// the viewer of large files, at its end. Nil gives the tab its editor
    /// back, empty until the text is here.
    /// - Parameter then: runs once its lines are counted.
    func showLog(_ new: LargeFile?, then: @escaping () -> Void = {}) {
        if let new, isLargeFile, let largeViewer {
            largeViewer.show(new)
            then()
            return
        }
        largeFile = new
        file = TextFile()
        text = ""
        undoManager?.removeAllActions()
        super.updateChangeCount(.changeCleared)
        editor?.load(self)
        let first = !remoteWasLoaded
        remoteWasLoaded = true
        DocumentWindow.tab(of: self)?.documentChangedKind()
        guard new != nil else { return }
        largeViewer?.whenCounted { [weak self] in
            self?.largeViewer?.view.moveToEndOfDocument(nil)
            then()
        }
        if first, let place { NSDocumentController.shared.noteNewRecentDocumentURL(place) }
        if first { FeedbackAsk.shared.fileOpened() }
    }

    // MARK: Pictures, videos, PDFs, documents and archives

    /// The file, when it is a picture, a video, a PDF, a document or an archive: shown in
    /// a viewer (`MediaViewer`) instead of the editor, and never read as
    /// text (a video of some GB opens at once). `text` is empty then, and
    /// nothing saves but a PDF's annotations.
    private(set) var media: MediaFile?
    /// The viewer that shows it, while a tab does.
    @ObservationIgnored weak var mediaViewer: MediaViewer?
    /// The open PDF, when it is one: the document's own, not the viewer's.
    @ObservationIgnored private(set) var pdf: PDFFile?

    /// It is a PDF whose annotations can be changed and saved
    /// (`PDFFile.limit`): known once it has been read.
    private(set) var annotatable = false

    // MARK: Hex

    /// The file's bytes, while the document shows them (`HexView`): any
    /// file when the person asks for it (`setHex`), and one that is neither
    /// text nor anything a viewer shows from the start. Nothing else of the
    /// file is here then: `text`, `largeFile`, `media` and `pdf` are empty,
    /// and the file is read again when hex closes.
    private(set) var hex: HexFile?
    /// The person has been warned, and let the bytes be changed.
    var hexEditing = false
    /// The file has nothing else to show.
    var hexOnly = false
    /// What the file showed as before hex: the way back to it.
    var hexCameFrom: MediaKind?
    /// How the list of a program's symbols was left (`ProgramViewer`).
    @ObservationIgnored var programPlace: ProgramViewer.Place?
    /// What to select once the bytes show.
    @ObservationIgnored var hexTarget: Range<Int>?
    /// The bytes that were typed last, one undo step while the typing goes on.
    @ObservationIgnored var hexTyping: HexOverwrite?
    /// The view that shows them, while a tab does.
    @ObservationIgnored weak var hexViewer: HexViewer?

    /// The document becomes the bytes `new`, or gets them again (after a
    /// save, or a change on disk).
    func becomeHex(_ new: HexFile) {
        hexTyping = nil
        media = nil
        closePDF()
        largeFile = nil
        file = TextFile()
        text = ""
        encoding = .utf8
        lineEnding = .lf
        hasBOM = false
        hex = new
        if let hexViewer {
            hexViewer.show(new)
        } else if counted {
            editor?.load(self)
            DocumentWindow.tab(of: self)?.documentChangedKind()
        }
        counted = true
    }

    /// Hex closes: what the file is instead is read next.
    func leaveHex() {
        hexTyping = nil
        hex = nil
    }

    /// The document is text, in the editor. A large file, a picture, a
    /// video, a PDF, a document, an archive and a file in hex aren't: they
    /// have no encoding, no language, no lines to blame.
    var holdsText: Bool { largeFile == nil && media == nil && hex == nil }

    /// Nothing saves the document: a large file, a picture, a video, an
    /// archive, a PDF that can't be annotated, a file in hex that isn't
    /// being edited, or a file on a host that isn't here yet.
    var isReadOnly: Bool { !holdsText && !annotatable && !canEditHex || remote?.isReady == false }

    /// What the file at `url` is, from its first bytes (`MediaKind`), or
    /// nil for a file the editor opens.
    private nonisolated static func mediaKind(of url: URL) -> MediaKind? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        let head = (try? handle.read(upToCount: MediaKind.headLength)) ?? Data()
        return MediaKind.detect(fileName: url.lastPathComponent, head: head)
    }

    /// The document becomes the picture, video, PDF, document or archive `new`: when it
    /// opens, and again when its file changes on disk (a Revert).
    private func openMedia(_ new: MediaFile) {
        let was = media
        media = new
        largeFile = nil
        file = TextFile()
        text = ""
        encoding = .utf8
        lineEnding = .lf
        hasBOM = false
        if new.kind == .pdf {
            if pdf == nil {
                pdf = PDFFile()
                pdf?.owner = self
            }
            pdf?.load(new.url)
        } else {
            closePDF()
        }
        if let was, was.kind == new.kind {
            mediaViewer?.reload(new)
        } else if was != nil || counted {
            // It was text (or a large file) and its file is now a
            // picture: its tab swaps the editor (emptied) for the viewer.
            editor?.load(self)
            DocumentWindow.tab(of: self)?.documentChangedKind()
        }
        if !counted {
            counted = true
            DispatchQueue.main.async { Telemetry.mediaOpened(new.kind, bytes: new.size) }
        }
    }

    private func closePDF() {
        pdf?.stop()
        pdf = nil
        annotatable = false
    }

    /// The PDF was read (or couldn't be), or, `replacing`, read again: what
    /// was done to the one before can't be undone in this one.
    func pdfChanged(replacing: Bool) {
        let can = pdf?.state == .ready && pdf?.limit == nil
        if annotatable != can { annotatable = can }
        // (A document that comes back from its recovery copy was read from there.)
        mediaMoved()
        if replacing {
            undoManager?.removeAllActions()
            super.updateChangeCount(.changeCleared)
        }
    }

    /// Where the file of a PDF is, and how large, after a save, or once a
    /// document that comes back from its recovery copy has its own file.
    private func mediaMoved() {
        guard let media, media.kind == .pdf, let url = fileURL else { return }
        let new = MediaFile(url: url, kind: .pdf, size: pdf?.size ?? media.size)
        guard new != media else { return }
        self.media = new
        mediaViewer?.moved(to: new)
    }

    /// A signed PDF is left as it is, and a copy of it opens, not saved yet,
    /// for annotating: written anew, so the signature is about nothing in it.
    func annotateCopy() {
        guard let pdf, pdf.limit?.offersCopy == true, let fileURL else { return }
        do {
            // (Where recovery copies are: AppKit takes this one for the new
            // document's, and does away with it when that is saved or closed.)
            let copy = RecoveryCopies.newURL(for: fileURL)
            try pdf.write(to: copy, copying: true)
            let document = try KiriDocument(for: nil, withContentsOf: copy, ofType: UTType.pdf.identifier)
            document.displayName = "\(fileURL.deletingPathExtension().lastPathComponent) copy"
            NSDocumentController.shared.addDocument(document)
            document.makeWindowControllers()
            document.showWindows()
            DocumentWindow.tab(of: document)?.model.annotate.openWhenShown()
        } catch {
            presentError(error)
        }
    }

    /// A file of `size` bytes at `url` is too large for the editor: whether
    /// to open it read-only, asking first unless it is open already (a
    /// Revert, or a file that grew past the limit while it was open),
    /// reopened as it was (a restored window) or only looked at (the
    /// folder sidebar's preview). False is Cancel.
    private func openLargeFile(at url: URL, size: Int) -> Bool {
        if isLargeFile || counted { return true }
        let controller = NSDocumentController.shared as? KiriDocumentController
        if controller?.opensQuietly(url) == true { return true }
        #if DEBUG || KIRI_SELFTEST
        if let answer = LargeFileAnswer.forTests { return answer }
        #endif
        let alert = NSAlert()
        let name = url.lastPathComponent
        let bytes = ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)
        alert.messageText = "“\(name)” is \(bytes)"
        alert.informativeText = "Files this large open read-only, for reading and searching. Lines show as they "
            + "are needed, and search runs on the whole file."
        alert.addButton(withTitle: "Open Read-Only")
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn
    }

    override nonisolated func read(from url: URL, ofType typeName: String) throws {
        // (A URL remembers the size it was last asked for, for a moment: the
        // file may have been emptied since.)
        var now = url
        now.removeAllCachedResourceValues()
        let size = (try? now.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
        let stream = MainActor.assumeIsolated { (NSDocumentController.shared as? KiriDocumentController)?.isStream(url) == true }
        // In hex: the bytes again, whatever they are now. And changed bytes
        // that come back from their recovery copy.
        let bytes = MainActor.assumeIsolated { () -> Bool in
            if isHexCopy(url) { hexEditing = true } else if hex == nil { return false }
            return true
        }
        if bytes {
            let file = try HexFile(url: url)
            MainActor.assumeIsolated {
                becomeHex(file)
                undoManager?.removeAllActions()
            }
            return
        }
        // A PDF that something is writing anew is empty for a moment: what
        // shows stays until there is more (another change, then). With
        // changes of its own, going back to an empty file, to one that can't
        // be read or to one that is no PDF any more would only lose them.
        let showsPDF = MainActor.assumeIsolated { media?.kind == .pdf }
        if showsPDF, MainActor.assumeIsolated({ isDocumentEdited }) {
            guard size > 0, Self.mediaKind(of: url) == .pdf else { throw CocoaError(.fileReadCorruptFile) }
        }
        if showsPDF, size == 0 { return }
        // A picture, a video, a PDF, a document or an archive: its viewer, at any size. (A
        // stream is never one: its first bytes can be read only once.)
        if !stream, let kind = Self.mediaKind(of: url) {
            MainActor.assumeIsolated { openMedia(MediaFile(url: url, kind: kind, size: size)) }
            return
        }
        // Unsaved text of a file on a host, from its recovery copy.
        if fileURL == nil { MainActor.assumeIsolated { recoverRemote(from: url) } }
        // It was one, and is text now.
        let wasMedia = MainActor.assumeIsolated { () -> Bool in
            guard media != nil else { return false }
            media = nil
            closePDF()
            return true
        }
        defer {
            if wasMedia { MainActor.assumeIsolated { DocumentWindow.tab(of: self)?.documentChangedKind() } }
        }
        // A large file with NUL in its first bytes is no text to read: hex,
        // without a question. (Nor is UTF-16, at that size.)
        let isLarge = MainActor.assumeIsolated { size >= Self.largeFileThreshold || isLargeFile }
        if isLarge, !stream, Self.holdsNUL(url) {
            try showAsHex(url)
            return
        }
        let large = MainActor.assumeIsolated { () -> Bool? in
            guard size >= Self.largeFileThreshold || isLargeFile || stream else { return nil }
            return openLargeFile(at: url, size: size)
        }
        switch large {
        case nil:
            do {
                try super.read(from: url, ofType: typeName)
            } catch let error as CocoaError where error.code == .fileReadUnknownStringEncoding {
                // Not text, and nothing a viewer shows: its bytes.
                guard MainActor.assumeIsolated({ remote == nil }) else { throw error }
                try showAsHex(url)
            }
        case false?:
            throw CocoaError(.userCancelled)
        case true?:
            // (A stream can't be read twice, so not in hex either.)
            if stream, Self.holdsNUL(url) { throw CocoaError(.fileReadUnknownStringEncoding) }
            let opened = try LargeFile(url: url)
            MainActor.assumeIsolated {
                let wasLarge = isLargeFile
                largeFile = opened
                file = TextFile()
                text = ""
                encoding = .utf8
                lineEnding = .lf
                hasBOM = false
                if wasLarge {
                    if let largeViewer, largeViewer.file !== opened { largeViewer.fileMayHaveChanged() }
                } else if counted {
                    // It grew past the limit while it was open: its tab
                    // swaps the editor (emptied) for the viewer.
                    editor?.load(self)
                    DocumentWindow.tab(of: self)?.documentChangedKind()
                }
                if !counted {
                    counted = true
                    DispatchQueue.main.async { Telemetry.fileOpened(language: .plainText, bytes: size) }
                }
            }
        }
    }

    /// NUL is among the first bytes of the file at `url`: it isn't text.
    private nonisolated static func holdsNUL(_ url: URL) -> Bool {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? handle.close() }
        return (try? handle.read(upToCount: 64 << 10))?.contains(0) ?? false
    }

    /// The file has no other view: it shows in hex.
    private nonisolated func showAsHex(_ url: URL) throws {
        let file = try HexFile(url: url)
        MainActor.assumeIsolated {
            hexOnly = true
            becomeHex(file)
        }
    }

    // MARK: Reading

    override nonisolated func read(from fileWrapper: FileWrapper, ofType typeName: String) throws {
        guard fileWrapper.isRegularFile, let data = fileWrapper.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let read: TextFile
        do { read = try TextFile(data: data) } catch { throw CocoaError(.fileReadUnknownStringEncoding) }
        let bytes = data.count
        MainActor.assumeIsolated {
            take(read)
            // The first read is the file opening (later ones are Revert):
            // its language and rough size, once it has its name.
            if !counted {
                counted = true
                if remote == nil { DispatchQueue.main.async { Telemetry.fileOpened(language: self.detectedLanguage, bytes: bytes) } }
            }
        }
    }

    /// Whether the opening of this file was counted (`Telemetry`, and as
    /// a day of use, `FeedbackAsk`).
    @ObservationIgnored private var counted = false {
        didSet { if counted, !oldValue { DispatchQueue.main.async { FeedbackAsk.shared.fileOpened() } } }
    }

    /// The document becomes `read`: when it opens, and again on Revert,
    /// which AppKit reads into the document that is already open.
    func take(_ read: TextFile) {
        endTyping()
        file = read
        text = read.text
        encoding = read.encoding
        lineEnding = read.lineEnding
        hasBOM = read.hasBOM
        editor?.load(self)
    }

    // MARK: Writing

    override func data(ofType typeName: String) throws -> Data {
        // A large file, a picture, a video, a PDF, a document or an archive is never
        // written as text: it isn't here. (A PDF is written by `PDFFile`.)
        guard holdsText else { throw CocoaError(.fileWriteNoPermission) }
        do { return try contents().data() } catch { throw CocoaError(.fileWriteInapplicableStringEncoding) }
    }

    /// What git blames (`EditorBlame`): the text as Save would write it.
    /// Nil for a file Kiri doesn't edit.
    var blameSource: TextFile? { holdsText ? contents() : nil }

    /// The text as it is now, in the format chosen for it.
    private func contents() -> TextFile {
        var f = file
        f.text = text
        f.encoding = encoding
        f.lineEnding = lineEnding
        f.hasBOM = hasBOM && encoding.isUnicode
        return f
    }

    override nonisolated func write(to url: URL, ofType typeName: String, for saveOperation: NSDocument.SaveOperationType,
                                    originalContentsURL absoluteOriginalContentsURL: URL?) throws {
        // The bytes: a copy of the file with the changes in it, which
        // AppKit then puts in the file's place in one step.
        let isHex = try MainActor.assumeIsolated { () throws -> Bool in
            guard let hex else { return false }
            try write(hex, to: url, isRecoveryCopy: saveOperation == .autosaveElsewhereOperation)
            return true
        }
        if isHex { return }
        // A PDF, checked before it is put where it is to go.
        let isPDF = try MainActor.assumeIsolated { () throws -> Bool in
            guard let pdf else { return false }
            try pdf.write(to: url)
            return true
        }
        if isPDF { return }
        // A recovery copy must never fail for the reason a save may: text
        // that doesn't fit the chosen encoding. It is kept as UTF-8 then,
        // without a word; the save itself still says what is wrong.
        if saveOperation == .autosaveElsewhereOperation {
            let data = MainActor.assumeIsolated { () -> Data? in
                var f = contents()
                if let data = try? f.data() { return data }
                f.encoding = .utf8
                return try? f.data()
            }
            if let data {
                try data.write(to: url, options: .atomic)
                MainActor.assumeIsolated { markRecoveryCopy(url) }
                return
            }
        }
        try super.write(to: url, ofType: typeName, for: saveOperation, originalContentsURL: absoluteOriginalContentsURL)
    }

    /// A save keeps a preview tab: a file that was saved here is one
    /// being worked on. (A recovery copy is no save.)
    override func save(to url: URL, ofType typeName: String, for saveOperation: NSDocument.SaveOperationType,
                       completionHandler: @escaping (Error?) -> Void) {
        // A large file (a picture, a video, a document, an archive) is read-only.
        // (Cancelled, so no alert says so: Save is off in the menus and on
        // the toolbar already.)
        if isReadOnly {
            completionHandler(CocoaError(.userCancelled))
            return
        }
        // What is typed so far is part of what is saved, and its undo step ends.
        if saveOperation != .autosaveElsewhereOperation { pdf?.commitTyping() }
        endTyping()
        super.save(to: url, ofType: typeName, for: saveOperation) { error in
            if error == nil, saveOperation != .autosaveElsewhereOperation {
                MainActor.assumeIsolated {
                    PreviewTabs.keep(self)
                    self.pdf?.saved()
                    self.mediaMoved()
                    self.hexSaved()
                    self.editor?.model.python?.saved()
                }
            }
            completionHandler(error)
        }
    }

    /// What is typed from here on is an undo step of its own. In the step of
    /// what was typed before a save (or a recovery copy, or a reload) it
    /// would be no change to AppKit: the document would show as saved, close
    /// without a question, and have no new recovery copy.
    func endTyping() {
        editor?.textView?.breakUndoCoalescing()
        hexTyping = nil
    }

    // MARK: Recovery copies

    /// AppKit keeps the recovery copy of a document that has a file beside
    /// that file, as "name (Autosaved).ext": in a project folder, where a
    /// build would compile it and git would list it. Kiri keeps them all in
    /// one place instead, with those of untitled documents (which AppKit
    /// puts there itself). AppKit's record of what to reopen holds
    /// bookmarks, so it finds them wherever they are.
    override func autosave(withImplicitCancellability autosavingIsImplicitlyCancellable: Bool,
                           completionHandler: @escaping (Error?) -> Void) {
        if let size = pdf?.size ?? hex?.size {
            // A large one has none: it would be written whole, every few
            // seconds of annotating (or of typing, in hex).
            guard size <= Self.largestRecoveredFile else {
                pdf?.typing?.isWritten = true
                super.updateChangeCount(.changeAutosaved)
                completionHandler(nil)
                return
            }
        }
        if let remote, hasUnautosavedChanges {
            // Text that took sudo to read stays off this Mac's disk.
            guard !remote.needsSudoToRead else {
                super.updateChangeCount(.changeAutosaved)
                completionHandler(nil)
                return
            }
            let copy = autosavedContentsFileURL ?? RecoveryCopies.newURL(for: URL(fileURLWithPath: "/" + remote.location.name))
            save(to: copy, ofType: UTType.plainText.identifier, for: .autosaveElsewhereOperation, completionHandler: completionHandler)
            return
        }
        guard let fileURL, hasUnautosavedChanges else {
            super.autosave(withImplicitCancellability: autosavingIsImplicitlyCancellable, completionHandler: completionHandler)
            return
        }
        let copy = autosavedContentsFileURL ?? RecoveryCopies.newURL(for: fileURL)
        save(to: copy, ofType: autosavingFileType ?? fileType ?? UTType.plainText.identifier,
             for: .autosaveElsewhereOperation, completionHandler: completionHandler)
    }

    /// Save, for a file on a host: the text is sent there (`RemoteFile`).
    override func save(withDelegate delegate: Any?, didSave didSaveSelector: Selector?, contextInfo: UnsafeMutableRawPointer?) {
        guard let remote else {
            super.save(withDelegate: delegate, didSave: didSaveSelector, contextInfo: contextInfo)
            return
        }
        remote.save { [self] saved in answer(delegate, didSaveSelector, saved, contextInfo) }
    }

    override func revertToSaved(_ sender: Any?) {
        if remote == nil { super.revertToSaved(sender) } else { revertRemote() }
    }

    /// Calls a delegate back as AppKit does: `document(_:didSave:contextInfo:)`,
    /// `document(_:shouldClose:contextInfo:)`.
    func answer(_ delegate: Any?, _ selector: Selector?, _ yes: Bool, _ contextInfo: UnsafeMutableRawPointer?) {
        guard let delegate = delegate as? NSObject, let selector, delegate.responds(to: selector) else { return }
        typealias Answer = @convention(c) (NSObject, Selector, NSDocument, Bool, UnsafeMutableRawPointer?) -> Void
        unsafeBitCast(delegate.method(for: selector), to: Answer.self)(delegate, selector, self, yes, contextInfo)
    }

    /// The largest PDF, or file in hex, (50 MB) that a recovery copy is kept of.
    #if DEBUG || KIRI_SELFTEST
    static var largestRecoveredFile = 50 << 20
    #else
    private static let largestRecoveredFile = 50 << 20
    #endif

    // MARK: Where the file is

    @ObservationIgnored override nonisolated var fileURL: URL? {
        didSet {
            let url = fileURL
            // Set on the main thread, since nothing here saves off it.
            if Thread.isMainThread {
                MainActor.assumeIsolated {
                    if location != url { location = url }
                    // Save As, of a file on a host: from now on the document
                    // is the new file on this Mac.
                    if url != nil, remote != nil { leaveRemote() }
                    mediaMoved()
                }
            } else {
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.location != url else { return }
                    self.location = url
                }
            }
        }
    }

    /// The language the file's name, or its first line, says it is in.
    var detectedLanguage: Language {
        guard holdsText else { return .plainText }
        let firstLine = file.text.prefix(200).split(separator: "\n", maxSplits: 1).first.map(String.init)
        return Language.detect(fileName: remote?.location.name ?? fileURL?.lastPathComponent, firstLine: firstLine)
    }

    // MARK: Changes on disk

    /// The file was changed by something else (git, a formatter, another
    /// editor). A document with no unsaved changes takes the file up; one
    /// with changes keeps them, and its next Save says the file has
    /// changed and asks which to keep, as AppKit does.
    override nonisolated func presentedItemDidChange() {
        super.presentedItemDidChange()
        DispatchQueue.main.async { [weak self] in self?.reloadIfChangedOnDisk() }
    }

    private func reloadIfChangedOnDisk() {
        // A large file follows its file itself (`LargeFileViewer`).
        if isLargeFile {
            largeViewer?.fileMayHaveChanged()
            return
        }
        // The document's own save is not news: it sets `fileModificationDate`.
        guard !isDocumentEdited, let fileURL, let fileType,
              let onDisk = (try? FileManager.default.attributesOfItem(atPath: fileURL.path))?[.modificationDate] as? Date,
              onDisk != fileModificationDate else { return }
        try? revert(toContentsOf: fileURL, ofType: fileType)
    }

    // MARK: The save format

    /// Changes the encoding, the line endings or the byte order mark: an
    /// undoable edit, so the document turns dirty.
    func change<V: Equatable>(_ keyPath: ReferenceWritableKeyPath<KiriDocument, V>, to new: V, actionName: String) {
        let old = self[keyPath: keyPath]
        guard old != new, holdsText, remote?.isReady != false else { return }
        self[keyPath: keyPath] = new
        // Unsaved changes, so no longer a preview.
        PreviewTabs.keep(self)
        undoManager?.registerUndo(withTarget: self) { document in
            MainActor.assumeIsolated { document.change(keyPath, to: old, actionName: actionName) }
        }
        undoManager?.setActionName(actionName)
    }

    func setEncoding(_ new: TextEncoding) { change(\.encoding, to: new, actionName: "Change Encoding") }
    func setLineEnding(_ new: LineEnding) { change(\.lineEnding, to: new, actionName: "Change Line Endings") }
    func setByteOrderMark(_ new: Bool) { change(\.hasBOM, to: new, actionName: "Change Byte Order Mark") }

    /// A large file (or a picture, a video, a document or an archive) has nothing to
    /// save, whatever happens to the (empty, unseen) editor behind it. (A
    /// PDF that comes back from its recovery copy is told that it has
    /// changes before it has been read.)
    override func updateChangeCount(_ change: NSDocument.ChangeType) {
        if isReadOnly, pdf == nil || change != .changeReadOtherContents { return }
        if [.changeDone, .changeUndone, .changeRedone].contains(change) {
            remote?.edited()
            FeedbackAsk.shared.edited(DocumentWindow.tab(of: self)?.model)
        }
        super.updateChangeCount(change)
    }

    /// Text that is being typed on a PDF's page is a change as soon as it is
    /// typed, though its undo step comes when the typing ends.
    override var isDocumentEdited: Bool { super.isDocumentEdited || pdf?.hasTypedText == true }
    override var hasUnautosavedChanges: Bool { super.hasUnautosavedChanges || pdf?.typing?.isWritten == false && pdf?.hasTypedText == true }

    /// Something was typed on a PDF's page.
    func typedOnPage() {
        PreviewTabs.keep(self)
        scheduleAutosaving()
        DocumentWindow.tab(of: self)?.window?.tabs.setNeedsRefresh()
    }

    override func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
        if isReadOnly, let action = item.action,
           [#selector(save(_:)), #selector(saveAs(_:)), #selector(saveTo(_:)), #selector(duplicate(_:))].contains(action) {
            return false
        }
        return super.validateUserInterfaceItem(item)
    }

    // MARK: Tabs and panels

    /// (AppKit names a document after its file, and one on a host has none.)
    override var displayName: String! {
        get { remote?.location.name ?? super.displayName }
        set { super.displayName = newValue }
    }

    /// A document opens as a tab (`DocumentWindow.place`): of the front
    /// window, or of a window of its own when that is asked for. It has a
    /// window controller only while its tab shows.
    override func makeWindowControllers() {
        DocumentWindow.place(self)
    }

    /// Its tab comes forward, in its window.
    override func showWindows() {
        guard let tab = DocumentWindow.tab(of: self), let window = tab.window else {
            super.showWindows()
            return
        }
        window.tabs.select(tab)
        window.makeKeyAndOrderFront(nil)
    }

    /// Sheets (the close question, Save As, a save that fails) show on its
    /// tab's window, also while another tab shows there.
    override var windowForSheet: NSWindow? {
        DocumentWindow.window(of: self) ?? super.windowForSheet
    }

    /// The close question is asked with its tab showing, so it is seen
    /// whose it is: from the tab's close button, closing the window, Close
    /// All and quitting.
    override func canClose(withDelegate delegate: Any, shouldClose shouldCloseSelector: Selector?,
                           contextInfo: UnsafeMutableRawPointer?) {
        if isDocumentEdited, let tab = DocumentWindow.tab(of: self), let window = tab.window {
            window.tabs.select(tab)
            window.makeKeyAndOrderFront(nil)
        }
        if remote != nil, isDocumentEdited {
            canCloseRemote { [self] close in answer(delegate, shouldCloseSelector, close, contextInfo) }
            return
        }
        super.canClose(withDelegate: delegate, shouldClose: shouldCloseSelector, contextInfo: contextInfo)
    }

    /// AppKit asks the document that shows when its window is to close
    /// (the window's close button goes there, not to `performClose`):
    /// the window has other tabs to ask about, so it is told no, and
    /// the window closes the way Close Window does (`DocumentWindow.closeWindow`).
    override func shouldCloseWindowController(_ windowController: NSWindowController, delegate: Any?,
                                              shouldClose shouldCloseSelector: Selector?, contextInfo: UnsafeMutableRawPointer?) {
        guard let window = windowController.window as? DocumentNSWindow, !window.closing else {
            super.shouldCloseWindowController(windowController, delegate: delegate, shouldClose: shouldCloseSelector,
                                              contextInfo: contextInfo)
            return
        }
        answer(delegate, shouldCloseSelector, false, contextInfo)
        DispatchQueue.main.async { window.performClose(nil) }
    }

    /// Its tab goes first (the window with its last tab), then the
    /// document. `kiri -w` and the files `kiri` made are told.
    override func close() {
        editor?.model.python = nil
        largeViewer?.stop()
        mediaViewer?.stop()
        closePDF()
        remote?.close()
        if let fileURL { (NSDocumentController.shared as? KiriDocumentController)?.endStream(fileURL) }
        DocumentWindow.documentWillClose(self)
        super.close()
        DispatchQueue.main.async {
            Waits.shared.check()
            NewFiles.shared.check()
        }
    }

    /// A window AppKit brings back at launch: a window of its own for the
    /// document that showed in it, never a tab of whichever window is in
    /// front. Its other tabs come back from the window's own state
    /// (`DocumentNSWindow.restoreState`).
    override func restoreWindow(withIdentifier identifier: NSUserInterfaceItemIdentifier, state: NSCoder,
                                completionHandler: @escaping (NSWindow?, (any Error)?) -> Void) {
        let window = DocumentWindow.makeWindow()
        window.identifier = identifier
        window.tabs.insert(DocumentWindow.tab(of: self) ?? DocumentTab(document: self, arriving: false))
        completionHandler(window, nil)
    }

    /// The window remembers its tabs' recovery copies for the next launch.
    @ObservationIgnored override nonisolated var autosavedContentsFileURL: URL? {
        didSet {
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                DocumentWindow.window(of: self)?.invalidateRestorableState()
            }
        }
    }

    /// The Save panel takes any name: a text editor saves a `Makefile` and
    /// a `.rs` file as readily as a `.txt`. A document that has never been
    /// saved is offered as plain text.
    override func prepareSavePanel(_ savePanel: NSSavePanel) -> Bool {
        savePanel.allowedContentTypes = []
        savePanel.allowsOtherFileTypes = true
        savePanel.isExtensionHidden = false
        savePanel.canSelectHiddenExtension = false
        savePanel.nameFieldStringValue = remote?.location.name ?? fileURL?.lastPathComponent ?? displayName + (pdf == nil ? ".txt" : ".pdf")
        return true
    }

    /// No "File Format" pop-up: the format is the text's own.
    override var shouldRunSavePanelWithAccessoryView: Bool { false }
}

/// Where the recovery copies of documents that have a file are kept.
enum RecoveryCopies {
    /// The folder AppKit keeps the copies of untitled documents in:
    /// `~/Library/Autosave Information`, or, in a launch that leaves saved
    /// state alone (`-ApplePersistenceIgnoreState YES`: a run from Xcode
    /// set up that way, the self-tests), a folder of that name in the
    /// temporary directory. Such a launch must not write among the real
    /// copies, and AppKit reopens nothing from the other folder.
    static var folder: URL {
        let temporary = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent("Autosave Information", isDirectory: true)
        if UserDefaults.standard.bool(forKey: "ApplePersistenceIgnoreState") { return temporary }
        return (try? FileManager.default.url(for: .autosavedInformationDirectory, in: .userDomainMask,
                                             appropriateFor: nil, create: true)) ?? temporary
    }

    /// A name no other copy has: "notes (Autosaved 3F9A61C2).md". Files of
    /// the same name in different folders each get their own.
    static func newURL(for file: URL) -> URL {
        let folder = folder
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = file.deletingPathExtension().lastPathComponent, ext = file.pathExtension
        while true {
            let tagged = "\(name) (Autosaved \(UUID().uuidString.prefix(8)))"
            let url = folder.appendingPathComponent(ext.isEmpty ? tagged : tagged + "." + ext)
            if !FileManager.default.fileExists(atPath: url.path) { return url }
        }
    }
}
