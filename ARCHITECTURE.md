# Architecture

This file describes how Kiri is built: its modules, its main objects, its data flows and the rules that keep it fast and safe. It is for people and for coding agents.

**Keep this file up to date.** When a change makes a statement or a diagram here wrong, correct it in the same pull request. See [How to keep this file correct](#how-to-keep-this-file-correct).

Other documents:

| Document | Content |
|---|---|
| [README.md](README.md) | What Kiri is, the keyboard shortcuts, the command line, how to build |
| [docs/FEATURES.md](docs/FEATURES.md) | How each feature behaves for the user |
| [docs/DESIGN.md](docs/DESIGN.md) | The design language: colors, type, glass, motion, components |
| [docs/TESTING.md](docs/TESTING.md) | Unit tests, self-tests and their flags |
| [docs/RELEASING.md](docs/RELEASING.md) | How to sign, notarize and publish a release |
| [AGENTS.md](AGENTS.md) | Working rules for coding agents, one file for each main folder |

## Contents

1. [Overview](#1-overview)
2. [Modules and dependencies](#2-modules-and-dependencies)
3. [Launch](#3-launch)
4. [Windows, tabs and documents](#4-windows-tabs-and-documents)
5. [Opening and saving files](#5-opening-and-saving-files), also [on a host](#files-on-a-host)
6. [The editor](#6-the-editor)
7. [Viewers and large files](#7-viewers-and-large-files)
8. [Previews](#8-previews)
9. [Git](#9-git)
10. [Folder windows](#10-folder-windows)
11. [Commands, shortcuts and the palette](#11-commands-shortcuts-and-the-palette)
12. [The `kiri` command](#12-the-kiri-command)
13. [Themes, settings and motion](#13-themes-settings-and-motion)
14. [Telemetry, feedback and updates](#14-telemetry-feedback-and-updates)
15. [Concurrency](#15-concurrency)
16. [Stored data](#16-stored-data)
17. [Security and privacy boundaries](#17-security-and-privacy-boundaries)
18. [Limits and timings](#18-limits-and-timings)
19. [Tests, CI and releases](#19-tests-ci-and-releases)
20. [Where to change what](#20-where-to-change-what)

## 1. Overview

Kiri is a native text editor for macOS 26. It is made for quick edits: open a file, change it, save it. It is not an IDE.

These decisions shape the code:

- **AppKit owns documents, windows and text. SwiftUI draws the chrome.** Documents are `NSDocument` objects. The editor is an `NSTextView` with TextKit 2. The tab strip, the status bar, the find bar, the palette and the settings are SwiftUI views.
- **The launch must be fast.** Nothing loads at launch unless the first window needs it. The video player is in a separate framework for this reason.
- **The file changes only when the user saves.** Unsaved text goes to recovery copies in a different folder.
- **Logic without UI goes into the KiriKit package.** It builds and has tests on Linux too, so CI checks it quickly.
- **Text stays on a solid surface. Only the chrome is glass.** See [docs/DESIGN.md](docs/DESIGN.md).

![The Kiri main window in light mode](docs/screenshots/01-editor-light.png)

## 2. Modules and dependencies

```mermaid
flowchart TD
    subgraph app["Kiri.app (App/)"]
        Kiri["Kiri<br/>App/Kiri"]
        Video["KiriVideo.framework<br/>App/KiriVideo"]
        Script["kiri shell script<br/>App/CLI/kiri"]
        Askpass["kiri-askpass<br/>App/CLI/kiri-askpass"]
        Notes["Release notes<br/>docs/release-notes"]
    end
    subgraph pkg["KiriKit package (KiriKit/)"]
        KiriKit["KiriKit<br/>models, logic, Honey UI"]
        KiriSyntax["KiriSyntax<br/>Tree-sitter engine"]
        KiriMarkdown["KiriMarkdown<br/>Markdown to HTML"]
    end
    TS["SwiftTreeSitter<br/>and the grammars"]
    MD["swift-markdown"]
    Sparkle["Sparkle<br/>updates"]
    Vaka["Vaka<br/>crash reports, analytics"]
    AVKit["AVKit"]

    Kiri --> KiriKit
    Kiri --> KiriSyntax
    Kiri --> KiriMarkdown
    Kiri --> Sparkle
    Kiri --> Vaka
    Kiri -. "loads at run time" .-> Video
    Kiri -. "bundles" .-> Script
    Kiri -. "bundles" .-> Askpass
    Kiri -. "bundles" .-> Notes
    Video --> AVKit
    KiriSyntax --> KiriKit
    KiriSyntax --> TS
    KiriMarkdown --> KiriKit
    KiriMarkdown --> MD
```

| Module | Folder | Responsibility | Platform |
|---|---|---|---|
| `Kiri` | `App/Kiri` | The app: documents, windows, editor, viewers, commands, settings | macOS 26 |
| `KiriVideo` | `App/KiriVideo` | The video player view and the MIDI player. It is the only code that uses AVKit | macOS 26 |
| `KiriKit` | `KiriKit/Sources/KiriKit` | Text file model, search, git parsers, SFTP and ssh, layout arithmetic, fallback lexer, Honey tokens and components | macOS and Linux. SwiftUI code is behind `#if canImport(SwiftUI)` |
| `KiriSyntax` | `KiriKit/Sources/KiriSyntax` | Tree-sitter parsing and highlight queries | macOS. On Linux it builds without Tree-sitter |
| `KiriMarkdown` | `KiriKit/Sources/KiriMarkdown` | The HTML page of the Markdown preview, front matter, HTML cleaning, Mermaid, and the pages of calendars and mails | macOS and Linux |

Rules for dependencies:

- `KiriKit` does not depend on another module or on a third-party package.
- The app target links `KiriKit`, `KiriSyntax` and `KiriMarkdown`. It embeds `KiriVideo.framework`, but **does not link it**. CI fails if a binary that loads at launch links `KiriVideo` or `AVKit`.
- `App/project.yml` (XcodeGen) defines the app project. `Kiri.xcodeproj` and `Info.plist` are generated and are not in git.
- `App/Package.resolved` and `KiriKit/Package.resolved` lock each package to a commit. `scripts/packages.sh` manages them.

### Files in KiriKit

| Area | Files |
|---|---|
| Text model | `TextFile`, `LineIndex`, `Language`, `Syntax` (token types and the fallback lexer), `LineHighlighter` (the colors of formats that work line by line), `CommentToggle`, `TextEdits`, `MultiCaret`, `Indentation` (what a file indents with, and why), `EditorConfig` (the indentation in `.editorconfig` files) |
| Python language servers | `PythonLanguageServer` (LSP session), `LSPFraming` (JSON messages on a byte stream), `PythonEnvironment` (virtual environment and package metadata) |
| Marks on a PDF | `PageMarks` (kinds and colors of marks, the corners of a marked line, the PDFs that Kiri does not change, the check of a saved PDF), `PageNotes` (tools, the style of a text box, formatted text, places on turned pages and of the card), `PageInk` (the lines of the pen: smooth, with few points, cut at the edge of the page), `PDFFontLengths` (a repair of what macOS writes) |
| CSV tables | `CSVTable` (records, cells, separator, copied text), `TableNumber` (numbers and the format of a column), `TableOrder` (the sort), `TableColumn` (the different values of a column), `TableFilter` (conditions, value lists and the rows that pass) |
| Search | `TextSearch`, `PageSearch` (a PDF, page by page), `FuzzyMatch`, `LanguageSearch`, `SidebarSearch`, `LargeFileSearch` |
| Large files and other file kinds | `LargeFile`, `MediaKind`, `OfficeDocument` (the formats of Office and iWork, and the check for files that Quick Look cannot show), `DocumentGaps` (what Quick Look leaves out of a document), `Archive` (zip and tar), `SevenZip` (7z, with a decoder for LZMA), `InstallerPackage` (pkg), `MIDIFile`, `CertificateFile` (certificates and provisioning profiles) |
| Bytes and programs | `HexFile` (reads bytes, keeps the changes, saves), `HexText` (offsets, digits, copied text), `ProgramFile` (what a program is), `MachO`, `ELF`, `PE`, `StaticLibrary` (the readers), `SymbolList` (filter and sort) |
| Git | `GitBlame` (parser, repository lookup), `GitChanges` (line diff), `GitState` (branch and uncommitted changes), `GitStatus` (parser, the mark of each file and folder), `GitFilters` (the programs that a repository names) |
| Files on a host (`Remote/`) | `RemoteLocation` (host and path, `ShellQuote`), `SSHCommand` (the arguments of ssh), `SSHConnection` (one host: SFTP, scripts, sudo), `SSHPrompt` (what ssh asks), `SSHConfigHosts` (host names for the panel), `ByteChannel` (a subprocess as a stream), `SFTPMessage`, `SFTPClient` (SFTP version 3), `RemoteFiles` (read, compare, save), `RemoteScripts` (the shell scripts that run on the host) |
| Layout arithmetic | `TabLayout`, `SplitLayout`, `SidebarLayout`, `TextZoomScale`, `StatusText`, `TitleBarAction` (what a double-click on a title bar does) |
| Folder and position | `FolderChanges`, `ExpandedFolders`, `FilePosition`, `FileIcon` |
| Commands and texts | `KeyCombo` (key combinations and the shortcut table), `CommandLineHelp`, `ReleaseNotes` |
| Honey design system | `Honey` (tokens), `HoneyThemes` (generated), `HoneyUI`, `HoneyGlass`, `HoneyComponents`, `StyleGallery`, `Fonts/` |

## 3. Launch

```mermaid
sequenceDiagram
    participant Main as KiriApp.init
    participant Del as KiriAppDelegate
    participant AK as AppKit
    participant LD as LaunchDocument
    participant Win as DocumentNSWindow

    Main->>Main: Telemetry.start, register fonts, ThemeController.start
    AK->>Del: applicationWillFinishLaunching
    Del->>Del: KiriDocumentController is the shared controller
    Del->>Del: Install the kiri:// handler, FrontEditor, LastOpened, WhatsNew
    AK->>AK: Restore windows, open files from Finder
    AK->>Del: applicationDidFinishLaunching
    Del->>LD: finishedLaunching
    Del->>Del: Start Updater and ZoomGestures
    LD->>LD: Wait for launch and restoration
    alt A file, a folder or a restored window is open
        LD-->>AK: Nothing to do
    else Nothing is open
        LD->>Win: LastOpened.reopen, or an empty document
    end
```

- `KiriApp` (`KiriApp.swift`) is the SwiftUI entry point. Its scenes are only the secondary windows: Settings, Keyboard Shortcuts and Command Line Tool. Debug builds also have the Style Gallery. These scenes do not open at launch.
- `KiriAppDelegate` creates the AppKit side. Editor windows are not SwiftUI scenes.
- `LaunchDocument` decides what a launch without a file shows. It acts only after the launch **and** the window restoration are complete.
- SwiftUI makes all items of the menu bar at launch. Format ▸ Language is the longest list, so at launch it has only the language of the front document. `LanguageMenu` adds the others 0.1 seconds after the first window shows.
- `-KiriLaunchTiming YES` prints the launch times (`LaunchTimer`).

**Rule:** do not add work to the launch path. Load a feature when the user uses it first.

## 4. Windows, tabs and documents

Kiri does not use the system's window tabs. One `NSWindow` holds all its tabs. A file that opens never makes a window, so tiling window managers have nothing to move.

```mermaid
classDiagram
    class DocumentNSWindow {
        NSWindow, tabbing off
    }
    class WindowTabs {
        tabs
        selected tab
        beside: tab or preview
        splitFraction
    }
    class DocumentTab {
        one tab of the strip
    }
    class KiriDocument {
        NSDocument
        file, encoding, line ending
        isReadOnly
    }
    class EditorModel {
        observable state for the UI
    }
    class EditorController {
        text view delegate
        LineIndex
    }
    class EditorContainerView {
        gutters, text view, overlays
    }
    class Viewer {
        HexViewer
        LargeFileViewer
        MediaViewer
        TextPreview
    }
    class FolderSession {
        root folder, FileNode tree
    }

    DocumentNSWindow "1" --> "1" WindowTabs
    WindowTabs "1" --> "1..*" DocumentTab
    WindowTabs "1" --> "0..1" FolderSession
    DocumentTab "1" --> "1" KiriDocument
    DocumentTab "1" --> "1" EditorModel
    DocumentTab "1" --> "1" EditorController
    DocumentTab "1" --> "1" EditorContainerView
    DocumentTab "1" --> "0..1" Viewer
```

| Type | File | Responsibility |
|---|---|---|
| `KiriDocumentController` | `KiriDocument.swift` | Opens documents, keeps the recent files and folders |
| `DocumentNSWindow` | `DocumentWindow.swift` | The window. It also answers the menu actions for its tabs |
| `WindowTabs` | `WindowTabs.swift` | The tabs of one window: selection, split, moves, close questions |
| `DocumentTab` | `WindowTabs.swift` | One document with its own editor, selection, scroll position and find bar |
| `EditorScreen` | `EditorScreen.swift` | The SwiftUI content of the window: sidebar, top bar, editor panels |
| `titleBar(of:)` | `TitleBarGestures.swift` | A view modifier. It makes the empty top bar move the window, and zoom, fill or minimize it on a double-click (`TitleBarAction` in KiriKit reads the setting of macOS) |
| `TabEditorSlot` | `EditorPanels.swift` | An AppKit view for one side of the window. It shows the view of the tab on that side |
| `FrontEditor` | `FrontEditor.swift` | Tells the menus which window, tab, document and folder are in front |

Important points:

- **One window controller for each window.** The controller moves to the document that shows. Because of this, AppKit's title, edited dot, Save command and sheets always use the selected tab.
- **A window has one or two slots.** The slots have fixed identities. A split shows a second tab, or the preview of the selected tab, in the second slot. `SplitLayout` in KiriKit holds the arithmetic.
- **A slot shows one view.** It takes the first one that the tab has: hex view, large-file viewer, media viewer, preview, editor.
- **Undo belongs to the document**, not to the window.
- **The preview tab** (`PreviewTab.swift`) shows files that the user looks through in the sidebar. An edit, a save, a double-click or Return keeps the tab.
- **Restoration:** `TabRestoration` stores each tab as a bookmark, a path and a recovery copy, plus the split and the folder. `FrameKeeper` stores the window frame.

New windows come only from: the first launch, `kiri -n`, a folder, Open in New Window, Move Tab to New Window, and a tab that the user drags out of the strip.

## 5. Opening and saving files

```mermaid
flowchart TD
    Start["File from Finder, sidebar, palette, kiri command or restoration"] --> Ctl["KiriDocumentController"]
    Ctl --> Open{"Already open?"}
    Open -- yes --> Select["Select its tab"]
    Open -- no --> Stream{"A stream from kiri - ?"}
    Stream -- yes --> LFV["LargeFileViewer, follows the stream"]
    Stream -- no --> Kind{"MediaKind.detect<br/>first bytes"}
    Kind -- "picture, video, PDF, document,<br/>archive, program, font, …" --> MV["MediaViewer<br/>read-only, but a PDF<br/>can be annotated"]
    Kind -- other --> Size{"50 MB or more?"}
    Size -- yes --> Ask{"Open it read-only?"}
    Ask -- yes --> LFV2["LargeFileViewer"]
    Ask -- no --> Stop["Nothing opens"]
    Size -- no --> TF["TextFile: detect encoding,<br/>BOM and line ending"]
    TF -- text --> Ed["Editor"]
    TF -- "binary file" --> Hex["HexViewer"]
```

- `KiriDocument` reads and writes files of this Mac on the main thread. The size limit of 50 MB keeps this fast enough.
- `TextFile` (KiriKit) detects the encoding in this order: BOM, UTF-16 without BOM, UTF-8, Windows Latin 1. It also finds the line ending. The editor always uses `\n`. A save writes the original encoding, line ending and BOM again.
- The file content selects the viewer. The file name does not. A PDF can have other bytes before its header, so `MediaKind` also accepts a header later in the first 512 bytes, but only with a second sign that the file is not text. A Word, Excel, PowerPoint or iWork document is a zip or an OLE file inside, as many other files are. For these two containers, the extension names the document. Without such an extension, a zip stays an archive.
- Fonts, programs, archives and MIDI files are found by their first bytes. A certificate has no clear sign at its start, so its extension also counts.
- SVG and RTF files are text. They open as a preview, and the user can switch to the text. Markdown, CSV, calendar and mail files open as text, and the user can switch to the preview.
- A zero byte means that a file is not text. The exception is one zero byte at the end of RTF.

### Saving

- `autosavesInPlace` and `preservesVersions` are `false`. **Only a Save command changes the file.**
- Five seconds after an edit, Kiri writes a recovery copy (`RecoveryCopies`) in `~/Library/Autosave Information`. A save, a revert or a close deletes the copy. After a crash, the next launch opens the document again with its unsaved changes.
- Each save, recovery copy and reload ends the undo step of the typing (`KiriDocument.endTyping`). Without this, AppKit does not count the next typed characters as a change.
- When another program changes the file, `presentedItemDidChange` reloads it if there are no unsaved changes. If there are unsaved changes, the next Save asks before it overwrites the file.
- `KiriDocument` has two properties for this. `holdsText` is true for text in the editor. `isReadOnly` is true if nothing can save the document. A PDF that can be annotated holds no text, but it is not read-only.
- A PDF is saved in a different way. See [section 7](#7-viewers-and-large-files).
- `CloseQuestion` asks about unsaved changes when a tab, a window or the app closes.

### Files on a host

Kiri opens files and folders on a host over SSH. It starts `/usr/bin/ssh` as a subprocess, so the configuration, the keys and the agent of the user apply. Kiri speaks SFTP version 3 over the input and output of ssh. Nothing is installed on the host.

```mermaid
flowchart LR
    Doc["KiriDocument<br/>no fileURL"] --> RF["RemoteFile<br/>one open file"]
    FS["FolderSession"] --> RT["RemoteTree<br/>one open folder"]
    Pal["PaletteController"] --> RB["RemoteBrowser<br/>Open Remote panel"]
    RF --> RL["RemoteLog<br/>a file that is followed"]
    RL --> RC["RemoteCopy<br/>private temporary file"]
    RC --> LFV["LargeFileViewer"]
    RF --> RH["RemoteHost<br/>one for each host"]
    RT --> RH
    RB --> RH
    RH --> SC["SSHConnection<br/>KiriKit"]
    SC --> SSH["ssh subprocesses"]
    SSH -- "SSH_ASKPASS" --> AP["kiri-askpass"]
    AP -- "socket" --> RA["RemoteAskpass"]
    RA --> Q["RemoteQuestions<br/>sheet"]
    Q --> Sec["RemoteSecrets<br/>memory, Keychain"]
```

- **Identity:** a file on a host has the URL `kiri-remote://host/path` (`RemoteLocation.url`). Only Kiri uses it, inside the app and in its saved state. Kiri does not register this scheme with macOS. The document has no `fileURL`, because AppKit reads and writes that itself. Use `KiriDocument.place` for the URL of a document on this Mac or on a host.
- **One connection for each host:** `RemoteHost` belongs to `RemoteHosts`. ssh shares one connection (`ControlMaster`) between the SFTP session and the scripts. The control socket is Kiri's own, in a private folder. When Kiri quits, it closes the connection.
- **Phases:** `RemoteFile.phase` is idle, connecting, loading, ready or failed. Until it is ready, `RemotePanel` shows in place of the editor.
- **Launch:** a restored tab or folder is idle. It connects when the user selects it or presses Connect.
- **Questions of ssh:** ssh starts `kiri-askpass` for a password, a passphrase, a code or the key of a new host. The script sends the text to `RemoteAskpass` through a socket. `RemoteQuestions` shows one sheet at a time. The script also sends the process number of the ssh that asks. With a jump host, more than one ssh can ask for the same secret. Kiri gives each of them the same answer. An answer was wrong only if the same ssh asks again.
- **Changes on the host:** nothing tells Kiri about them. `RemoteHosts` checks the open files when Kiri becomes active, and only over a connection that is open.

**Saving on a host** (`RemoteFiles.save`)

```mermaid
flowchart TD
    S["Save"] --> C{"Is the file on the host<br/>the one that Kiri read?"}
    C -- no --> Ask["Ask: overwrite, reload or cancel"]
    C -- yes --> W{"Can it be written?"}
    W -- no --> Sudo["Error. Offers sudo<br/>if the host has it"]
    W -- yes --> T["Send the text to a new file<br/>.kiri-xxxx beside it"]
    T --> Copy["The host copies it<br/>into the original file"]
    Copy --> Check["Check the size,<br/>delete .kiri-xxxx"]
```

- The host copies over the old text and then cuts the file to the new length. Thus the file is never empty during the copy. A host without the SFTP extension `copy-data` does the copy with `cat`, which empties the file first.
- A save sends the text as it was at ⌘S. Text that you type during the save stays unsaved. A second ⌘S during a save sends the text of that moment next. If the tab closes, `RemoteFile` sends until the host has all of the text.
- A connection that breaks while Kiri sends the text does not change the file. If the copy on the host fails, `.kiri-xxxx` stays, and the message names it. The next save that works deletes it.
- A file that is longer than the saved text is saved if it starts with that text: a program added to it during the save. Kiri then treats the addition as a change on the host.
- Kiri keeps `..` in a path. `RemoteFiles.resolve` asks the host where it leads, because the folder before it can be a link.
- Kiri never renames a file over the original. Thus the owner, the group, the permissions and the links stay.
- For a file of up to 1 MB Kiri compares the content before a save. For a larger file it compares the size and the time.
- **sudo:** `SSHConnection.elevatedFiles` starts the SFTP server of the host with `sudo`, on a channel of its own. The password goes through the input of ssh, never through the arguments. Only the file that the user selects uses this channel.
- **A document that closes or quits** waits for the save. Code that must run while the app quits never waits for the main actor. It uses `Task.detached` and `OnMain.run`.

**Logs on a host** (`RemoteLog`)

- For a file of 50 MB or more, `tail -c … -F` on the host sends the last 10 MB and then each new line. `RemoteCopy` writes this to a private temporary file, and `LargeFileViewer` follows that file.
- Load Whole File starts a second copy from the first byte. When it is complete, it replaces the first copy in the viewer. If no data comes for one second, Kiri asks the host for the size again. Thus the load also ends when the file becomes shorter.
- Kiri deletes the copy when the tab closes and when Kiri quits. After a crash, the next use of a host deletes what is left.

## 6. The editor

`EditorView.swift` connects SwiftUI and AppKit. `EditorTextView.swift` holds `KiriTextView`, an `NSTextView` on TextKit 2.

**Rule: never read `layoutManager` on the text view.** AppKit then changes the view to TextKit 1 for the rest of its life. Use `textLayoutManager`.

```mermaid
flowchart LR
    Key["Key press"] --> TV["KiriTextView"]
    TV --> Storage["NSTextStorage<br/>the text"]
    Storage --> EC["EditorController"]
    EC --> LI["LineIndex<br/>updated for the edit"]
    EC --> Doc["KiriDocument.text"]
    EC --> Model["EditorModel"]
    Model --> SB["Status bar and menus"]
    EC --> SH["SyntaxHighlighter"]
    EC --> Find["FindController"]
    EC --> Blame["EditorBlame"]
    EC --> Changes["EditorChanges"]
    EC --> Carets["EditorCarets"]
    LI --> Gutter["LineNumberGutter"]
```

- **The text storage is the source of truth.** `EditorController` copies the text to the document after each edit.
- `LineIndex` maps offsets to lines. It changes only the lines that an edit touches.
- `EditorModel` is the observable state that SwiftUI reads. It also owns the find, palette and Go to Line controllers of the tab.

### Overlays

The effects are Core Animation layers above or below the text. They never change the text layout or the text storage.

| Type | Draws |
|---|---|
| `EditorEffects` | The gliding caret, the current line, the matching bracket |
| `EditorMarks` | Find matches, only in the visible area |
| `PythonUnderlines` | Visible diagnostic ranges and a nonactivating tooltip panel |
| `CaretLayers` | The extra carets and selections of multi-line editing |

### Multi-line editing

`EditorCarets` keeps the extra carets. The first caret is the normal selection of the text view. `MultiCaret` and `TextEdits` in KiriKit calculate where the carets go and which edits one key makes. One group of edits is one undo step.

### Indentation

`EditorModel.indentation` has all that Kiri knows about the indentation of the file. `Indentation.style` selects from it, in this order: the user's selection in the status bar, `.editorconfig`, the text, the language, the setting. Tab, ⇧Tab, Shift Right, Shift Left and the status bar use `EditorController.indent` or this style.

- `IndentStyle.detect` reads the start of the text when a file loads and when typing pauses. If a key needs the style before the pause, `EditorController.indent` reads the text first.
- An edit that only adds a wider step, such as 8 spaces in a file with 4, does not change the detected style (`Indentation.textEdited`). Thus a second Tab adds one level again. A text that replaces all of the text is read as a new one.
- `EditorConfig` reads the files off the main thread, so a file opens without a wait for them. Kiri reads them again when the document moves and when the editor gets the keyboard.
- The files can come from anywhere. The time to match a pattern is limited by its length and the length of the path.

### Syntax highlighting

```mermaid
sequenceDiagram
    participant EC as EditorController (main)
    participant SH as SyntaxHighlighter (main)
    participant Q as Syntax queue (one for each editor)
    participant TS as SyntaxEngine

    EC->>SH: Edit: range and new length
    SH->>SH: Increase the text version, keep the edit
    SH->>Q: Immutable copy of the text and the edits
    Q->>TS: Load the grammar once, parse incrementally
    TS-->>Q: SyntaxSnapshot with its version
    Q-->>SH: Back on the main thread
    alt The version is still current
        SH->>SH: Color the visible text and a margin
    else The text changed in the meantime
        SH->>Q: Parse again
    end
```

- Only one parse runs at a time for each editor. New edits wait and go into the next parse.
- Only the visible text and a margin around it get colors. A scroll colors more.
- `FallbackHighlighter` (KiriKit) handles formats without a grammar, such as TOML, INI, XML, SQL and Dockerfile. It also handles files that are too large for Tree-sitter.
- Offsets in the app are UTF-16 code units. Tree-sitter uses bytes of UTF-16 text, so a byte offset is two times the UTF-16 offset.
- To add a language, follow the steps in [KiriKit/AGENTS.md](KiriKit/AGENTS.md).

### Python language servers

The status bar starts one `PythonProject` per local workspace on request. The root is the open sidebar folder if it contains the file. Otherwise Kiri walks up to an active root, a root with a saved environment or the first directory containing `pyproject.toml`, `ty.toml`, `pyrightconfig.json` or `.git`, falling back to the file’s directory. Existing and newly opened Python tabs under that root share one server. Each `EditorPython` owns its tab’s diagnostics, text version and pending lookup.

`PythonLanguageServer` assigns request IDs across tabs and maps each reply back to the requesting document and its local ID. Versions for a URI keep increasing if the tab closes and reopens. `PythonLanguageServer` runs the executable through `ProcessChannel`. It passes the root in both `rootUri` and `workspaceFolders`. It sends client settings after initialization so Basedpyright starts analysis. The settings are empty by default. It negotiates full or incremental synchronization. For incremental servers a change replaces the entire previous range.

The `PythonPackages` sheet scans a selected environment on a background task. `PythonEnvironment` validates `pyvenv.cfg` and the executable in `bin` on selection and before server startup. The package scan reads the name and version from `.dist-info/METADATA`, `.egg-info/PKG-INFO` or a single `.egg-info` file without executing Python. Changing the environment restarts only a running server for that root and reopens its current buffers under the same root. Kiri skips root discovery during this restart. The client sends ty the environment folder in `initializationOptions.configuration.environment.python`. It sends Pyright and Basedpyright the interpreter path in `settings.python.pythonPath`, preserving the symlink inside the environment.

The editor sends a snapshot after a typing pause and flushes pending edits before a save notification. Completion and definition requests first flush pending edits in every tab of the project. It discards diagnostics for another file or an older version. Unversioned diagnostics refer to the latest snapshot sent. `KiriTextView` offers plain completion names through AppKit if the selection and text still match. For servers that advertise `definitionProvider`, Control-click requests `textDocument/definition` at the clicked UTF-16 position. The editor ignores superseded requests. It uses Go to Line in the current document or `SidebarOpen` for another local file. Closing a tab or changing its file or language detaches that document. Selecting Python joins an active project. Previewing a language in the palette leaves the connection unchanged. The last document to disconnect shuts the server down. Stop Project Server disconnects all members.

### Find

`FindController` uses `TextSearch` in KiriKit. It searches a short text immediately on the main thread. It searches a longer text on a background queue after a short pause. A new query cancels the old search. The query is the system's shared find text.

In a PDF it uses `PageSearch`, one page at a time on the background queue, from the current page. A match is a page and an offset in the text of that page.

## 7. Viewers and large files

`KiriDocument.isReadOnly` is true when the document has a `largeFile` or a `media` value, or shows in hex without permission to change bytes. Nothing can save such a document.

```mermaid
flowchart LR
    Doc["KiriDocument"] --> LF["LargeFile<br/>KiriKit"]
    LF --> LFV["LargeFileViewer<br/>LargeFileView"]
    LF --> LFS["LargeFileSearch<br/>all cores"]
    Doc --> MV["MediaViewer"]
    MV --> IV["ImageViewer<br/>ImageIO"]
    MV --> VV["VideoViewer"]
    VV -. "Bundle.load" .-> KV["KiriVideo.framework"]
    MV --> AV["ArchiveViewer<br/>ArchiveReader"]
    MV --> DV["DocumentViewer<br/>DocumentCheck"]
    DV -. "by name" .-> QL["QLPreviewView<br/>QuickLookUI"]
    MV --> SV["ProgramViewer<br/>ProgramFile"]
    MV --> OV["MIDIViewer, FontViewer,<br/>CertificateViewer"]
    OV -. "MIDI: Bundle.load" .-> KV
    Doc --> HV["HexViewer<br/>HexView, HexFile"]
    Doc --> PF["PDFFile<br/>PDFKit"]
    MV --> PV["PDFViewer<br/>PageOverlay"]
    PV --> PF
```

**Large files**

- `LargeFile` reads with `pread`. It does not use `mmap`: if another program shortens a mapped file, the app gets `SIGBUS` and stops.
- It keeps a sparse line index, with one checkpoint for each group of lines. It counts the lines in the background on all cores.
- `LargeFileView` draws only the visible lines.
- The viewer checks the file size at a fixed interval. If the file grew, it reads the new part. If the file became shorter, it starts again.

**Videos**

- `VideoPlugin` loads `KiriVideo.framework` when the first video opens. It finds the view with `NSClassFromString("KiriVideoView")` and uses selector names.
- The app and the framework share no Swift types. If you rename something in `KiriVideoView.swift`, change `VideoViewer.swift` also. The same is true for `KiriMIDIPlayer.swift` and `MIDIViewer.swift`.
- `MIDIViewer` uses the same framework, for `AVMIDIPlayer`. `MIDIFile` (KiriKit) reads the title, the tempo and the tracks.

**PDFs**

- `KiriDocument` owns the open PDF (`PDFFile`). The viewer only shows it. Thus the PDF stays when its tab moves to another window or side.
- `PDFFile` reads the file on a background queue. It keeps a file of up to 256 MB in memory, because PDFKit reads the pages later and another program can change the file in the meantime. It also reads the size of each page there, because `PDFView` asks for all of them at once.
- Find uses a second `PDFDocument` with the same bytes (`PDFPageText`). It never touches the one on the screen.
- `PageOverlay` draws find's matches and the annotations of the file over each page. PDFKit draws annotations at the size of the page and enlarges them, so they are not sharp. Highlights and matches multiply into the page.
- `PDFMarking.swift` marks the selected text, and selects an annotation with a click. `AnnotateController` holds the tool, the color and the state of the annotation bar (`AnnotateBar`).
- `PDFPlacing.swift` handles the mouse and the arrow keys on notes and text boxes. `PDFWriting.swift` opens the note card (`NoteCard`) and the text view over a text box. Places are those of the page as it shows (`TurnedPage` in KiriKit), so turned and cropped pages need no code of their own.
- `NoteAnnotation` and `TextBoxAnnotation` (`PDFItems.swift`) draw themselves, on the overlay and into the file. The text view, the overlay and the file use the same layout (`TextBoxLayout`), so the lines break at the same words. Kiri reads the notes of a file as `NoteAnnotation`.
- `PDFDrawing.swift` follows the mouse while the pen draws. `PagePen` (KiriKit) makes the line smooth with each event. It leaves out the points that do not change the shape. `LiveLine` shows the line in layers over the page, and only the last layer changes. Thus the time for each event does not depend on the length of the line or on the other annotations. The pressure is not used.
- A line becomes an `InkAnnotation` (`PDFInk.swift`), with the same curves as on the screen. A save first ends a line that is being drawn. A recovery copy does not: the next one has the line.
- `InkReader` reads how a drawing of another app looks. Kiri changes its color or width only if it knows the complete look. If not, PDFKit would lose a part, for example the pressure.
- PDFKit draws an annotation again when its color changes, also when the old color comes back. Thus a note keeps a copy of itself from before the first new color (`NoteAnnotation.keepLook`). After Undo, this copy draws the look into the file. It is never on a page.
- PDFKit loses the proportions of an annotation whose look is stretched to fit. Kiri does not move such an annotation, or change its color (`PDFDetails.isStretched`).
- A text box is never changed in place. Kiri puts a new one in its place (`PDFFile.replace`), so Undo brings back the original with all that the file says about it.
- `PDFTyping.swift` keeps the text that the user types. The annotation has the text after each key, so a save and a recovery copy have it too. The undo step comes when the typing ends or with ⌘S. Until then `KiriDocument` reports the change itself (`isDocumentEdited`, `hasUnautosavedChanges`).
- PDFKit does not tell about formatted text, replies, borders and callouts. `PDFDetails.swift` reads them with Core Graphics, for one page when it is needed.
- `PDFFile` makes each change of an annotation (`add`, `remove`, `recolor`, `move`, `setText`, `replace`) and registers it with the undo manager of the document. When Kiri reads the file again, it removes these undo steps, because they belong to the old `PDFDocument`.
- PDFKit writes the name of the Mac user into a new annotation. Kiri removes it.
- PDFKit loads at launch without Kiri, because macOS loads it for the text view. Thus the viewer is part of the app and not a framework, as the video player is.

**Saving a PDF** (`PDFSaving.swift`)

```mermaid
flowchart TD
    Save["Save, or a recovery copy"] --> Limit{"AnnotationLimit?"}
    Limit -- "too large, signed,<br/>encrypted, restricted" --> Refuse["Error, nothing is written"]
    Limit -- none --> Write["PDFKit writes a new temporary file"]
    Write --> Check{"Opens without a password?<br/>Same pages and annotations?"}
    Check -- no --> Error["Error, the original does not change"]
    Check -- yes --> Swap["The new file replaces the original"]
```

- PDFKit always writes the complete file. The check compares the annotations of each page with the document in memory: type, position, text, the color of each annotation that Kiri changed, and the points and the width of its lines.
- macOS writes the fonts of new text without their length, and a strict reader then reports a damaged file. Kiri adds the lengths before the check (`PDFFontLengths`).
- The check reads the page tree of the new file with Core Graphics. PDFKit needs seconds to find the pages of a file with thousands of pages.
- `AnnotationLimit` (KiriKit) names the PDFs that Kiri never changes. A file over 256 MB is one of them, because Kiri reads its pages from the file itself.
- A signature counts only if its byte range still fits the file (`PDFSignature`). "Annotate a Copy" writes a copy with PDFKit, so the signature in the copy is not valid.
- `PDFFile` keeps a SHA-256 hash of the file that it saved. Thus it does not read its own save again.

**Documents of Office and iWork** (`DocumentViewer.swift`)

- macOS Quick Look draws the document (`QLPreviewView`). Other processes of macOS read most files. Kiri has no reader for these formats.
- `QuickLookView` loads QuickLookUI and finds `QLPreviewView` by name when the first document shows. **The app does not link QuickLookUI**, because the link makes the launch slower. Kiri uses only its public API. It needs no framework of its own, as `KiriVideo` is, because no Kiri code depends on QuickLookUI types.
- The viewer reads a file only when its tab shows. When documents follow each other in less than 0.3 s (fast clicks in the sidebar), it waits 0.3 s. Thus it draws only the document that stays.
- Quick Look does not report a failure. It shows the icon of the file. Thus `DocumentCheck` (KiriKit) first looks for the known failures, off the main thread: a zip without a list of its parts, and files of Word 95, Excel 95 or older. It reads only the list of the zip or of the OLE file. If it is not sure, Quick Look tries.
- Quick Look leaves out parts of a document and does not say so: a sheet's rows after 4,096 and columns after IV, the charts of `.xlsx` files, and the charts of `.docx` files. `DocumentGaps` (KiriKit) finds this off the main thread while Quick Look draws, and `MediaStatus.notice` shows it above the document. For an `.xlsx` it looks for the chart parts in the list of the zip. It reads the XML of each sheet until it finds a cell with content after the limit. It stops at a limit of bytes and of time, and the notice then says "may". `SheetScan` reads only tag names and cell positions, and expands no entity. Kiri does not read `.xls` and `.xlt` files, so their notice always says "may". Slides show their charts.
- Quick Look shows its own progress and its own field for a password. Kiri does not get the password.
- When the file changes on disk, the viewer calls `refreshPreviewItem`. Slides stay at their place. Other documents go to the top.
- Word, Excel and most iWork documents are in a `WKWebView` inside `QLPreviewView`. The viewer finds it to zoom with ⌘+, ⌘− and ⌘-scroll. Slides have no such view and zoom only with a pinch.
- `DocumentShield` is above the preview. It takes dropped files, which the web view would take. See section 17 for its second task.
- iWork documents that are a folder (a package) are not supported. They are folders in Kiri.

**Archives**

- `ArchiveReader` reads only the list of files: the central directory of a zip, the headers of a tar, the header at the end of a 7z, or the table of contents of a package. It never unpacks files.
- The list of a 7z is usually compressed itself. `SevenZip` has its own decoder for LZMA, because macOS has no public one for this form.

**Hex view** (`HexView.swift`, `HexViewer.swift`, `KiriDocument+Hex.swift`)

- `KiriDocument.hex` is the `HexFile` while the document shows its bytes. The document reads the file again when it goes to hex and when it goes back. Thus unsaved changes must be saved first.
- `HexFile` (KiriKit) reads with `pread` and never uses `mmap`. It keeps each changed page of 4 KB in memory. A change replaces bytes, and the length never changes. A save writes a new file in one step.
- A recovery copy of changed bytes has an extended attribute, so that it opens in hex again.
- `HexView` draws only the visible rows. `OverlayScroller` is the scroller of `HexView` and `LargeFileView`.

**Programs** (`ProgramViewer.swift`)

- `ProgramFile` (KiriKit) reads the headers and the symbol table of Mach-O, ELF, PE and COFF files and of static libraries. It never loads or runs a file. It treats each offset and size in the file as wrong until it has checked it.
- `Demangler` (app) makes the names of Swift and C++ readable. It uses the functions of the Swift and C++ libraries that every app has.
- `SymbolList` (KiriKit) filters and sorts off the main thread.

**Fonts and certificates**

- `FontViewer` reads the font with CoreText from the data of the file. It does not register the font. `FontGrid` draws only the visible characters.
- `CertificateFile` (KiriKit) reads DER. The app adds the fingerprints with CryptoKit. Kiri does not check trust.

## 8. Previews

A preview shows the text of a tab in another way. The tab can switch between the text and the preview (⌃⌘P), or show them side by side.

- `TextPreview` (`TextPreview.swift`) is the protocol of a preview. `MarkdownPreview` shows Markdown, SVG, calendar and mail files. `TablePreview` shows CSV files. `RichTextPreview` shows RTF files. `TextPreviewKind` has the kinds.
- The same file has the part of `DocumentTab` that switches. It gives the preview the text and the line at the top, and gets the top line back.
- A tab makes its preview when the user switches for the first time, never at launch.
- Find, Go to Line, an edit by a command and another language go back to the text.

### Markdown and SVG

```mermaid
flowchart LR
    Text["Editor text"] --> HTML["MarkdownHTML.render<br/>background task"]
    FM["FrontMatter"] --> HTML
    RH["RawHTML<br/>cleans raw HTML"] --> HTML
    Syn["Tree-sitter<br/>colors code blocks"] --> HTML
    HTML --> Page["WKWebView<br/>page loaded once"]
    Page -- "kiri-preview: requests" --> PF["PreviewFiles<br/>checks each path"]
    PF --> Disk["Pictures in the document's folder"]
    Page -- "diagram in the file" --> Mer["Mermaid and DOMPurify<br/>loaded only then"]
```

- `MarkdownPreview.swift` owns the web view. `KiriMarkdown` makes the HTML and holds the page's stylesheet and scripts (`Web/`).
- The page loads once. Later changes replace the content through `kiriPreview.show`, so the scroll position and the zoom stay.
- Each block has a `data-line` attribute. Kiri uses it to keep the position when the user switches between text and preview.
- A preview beside its text renders again after a short pause in typing.
- Section 17 lists the security rules of the preview.

### Calendars, mails and RTF

- `CalendarFile` and `MailMessage` (KiriMarkdown) read the text. `CalendarPage` and `MailPage` make the HTML, which shows in the same web view as Markdown.
- The message of a mail is in a shadow tree of the page, so its styles do not change the page. `RawHTML` cleans it as it cleans the HTML in Markdown, but keeps the styles.
- `RichTextPreview` is a read-only `NSTextView`. AppKit reads the RTF on a background thread.

### CSV tables

```mermaid
flowchart LR
    Text["Editor text"] --> Bytes["UTF-8 bytes"]
    Bytes --> CSV["CSVTable<br/>starts of the records"]
    CSV --> Content["TableContent<br/>names, number formats, widths"]
    Content --> View["TableView<br/>draws the cells in sight"]
    View -- "click on a header" --> Order["TableOrder.sorted<br/>order of the records"]
    Order --> Content
    View -- "filter button" --> Panel["TableFilterPanel"]
    Panel --> Columns["TableColumns<br/>records that pass, value lists"]
    Columns --> Content
```

- `CSVTable` (KiriKit) keeps the bytes of the text and where each record starts. It reads a cell only when something needs it. It finds the separator from the first records.
- A quote that never closes is plain text. `CSVTable` finds this in linear time, and a notice names the line.
- `TableNumber` (KiriKit) reads a number with a decimal point or a decimal comma. The decimal sign is the same for all cells of a column.
- `TableOrder` (KiriKit) sorts the numbers of the records, not the text. The sort is stable. It sorts all records.
- `TableColumn` (KiriKit) reads a column once, on all cores. It keeps each different value once, and a number for each record that names its value. Thus a condition examines each different value one time.
- `TableColumns` (KiriKit) keeps the columns that a filter or a value list needed. It gives the records that pass all filters, and the value list of a column. A value list uses the filters of the other columns only.
- `TableContent` is one state of the table and does not change. A sort or a filter makes a new one with the same `CSVTable`. It keeps the sorted order of all records and shows those that pass the filters. Thus a filter does not wait for a sort.
- `TableFilterPanel` is the card below a filter button. It is a SwiftUI view in the table. `TablePreview` has the filters, and applies each change at once.
- `TableView` is an `NSScrollView` whose document view (`TableBody`) draws the cells itself. An `NSTableView` with a view for each cell is too slow with hundreds of columns. `TableHeader.swift` has the header and the line numbers. They do not scroll with the rows.
- `TableBody` and `TableHeader` make their own accessibility elements for rows, column headers and filter buttons.
- `EditorModel.tableStatus` has the separator and the number of rows for the status bar.
- The separator, the header choice, the sort, the filters and the column widths belong to the tab. Kiri does not store them, and the file does not change.

## 9. Git

`GitRunner` starts git as a subprocess. KiriKit parses the output (`GitBlame`, `GitState`, `GitStatus`) and compares the lines (`GitChanges`).

| | Blame | Changes | Marks of the sidebar | Branch in the top bar |
|---|---|---|---|---|
| Controller | `EditorBlame` | `EditorChanges` | `FolderGit`, one for each `FolderSession` | `WindowBranch`, and `RepositoryState`, one for each repository |
| Scope | One tab, off by default | All windows, on by default | The same setting as Changes | All windows, always on |
| Git command | `git blame --porcelain` with the current text | `git cat-file blob HEAD:./<name>` | `git status --porcelain=v1 -z` in the folder of the window | `git status --porcelain=v2 --branch` |
| Runs when | The column shows, typing stops, Kiri becomes active | The file opens, Kiri becomes active | 0.2 s after the sidebar shows first, after a change that `FolderWatcher` reports, Kiri becomes active | A file of the repository shows, after a change that `FolderWatcher` reports, Kiri becomes active |
| Between runs | Changed lines show as not committed | Kiri compares the committed text with the editor text after each edit | The old marks stay | The old branch stays |

`FolderGit` and `RepositoryState` each run git once at a time. After an answer they wait at least 1 s, or five times as long as git needed. Changes during this time cause one more run.

Rules for `GitRunner`:

- It uses Homebrew's git, or Apple's git if the developer tools are installed. It never causes the macOS dialog that offers to install the tools.
- It sets `GIT_OPTIONAL_LOCKS=0` and `GIT_TERMINAL_PROMPT=0`, and `GitRunner.offline` adds `-c core.fsmonitor=false` to every command. Thus git does not write to the repository, ask for a password or start a program that the repository names.
- `git status` and `git blame` also compare files through the filters of the configuration (`filter.<name>.clean`). Kiri turns off the filters that the repository itself names (`filterOverrides`, `GitFilters`), and keeps the filters of the user, for example Git LFS. `git status` does not look into submodules, because git would start there with the configuration of the submodule.
- All git commands go through `GitRunner.offline`, so git connects to no server. Thus a partial clone has no changes and no blame for a file whose text is not on the Mac.
- `git show` gets the message of a commit with `--no-show-signature`, because git can start another program to check a signature.
- Each run has a time limit and can be cancelled.

**The branch in the top bar**

- `WindowBranch` belongs to `WindowTabs`. It finds the repository of the file that shows. Without a file, it uses the folder of the window. A file on a host has no branch.
- `RepositoryState` keeps the last `GitState`. `BranchLabel` shows it.
- `FolderWatcher` reports changes in the repository. `GitRepository.affectsState` ignores the objects of git and the folders that `FolderIndex` skips. In a worktree or a submodule, a second watcher follows the git folder.
- For a repository that contains the home folder, Kiri does not look for untracked files and watches only the git folder. Without this rule, macOS asks for access to Documents, Photos and other folders.

## 10. Folder windows

```mermaid
flowchart LR
    FSEvents --> FW["FolderWatcher"]
    FW --> FC["FolderChanges<br/>KiriKit"]
    FC --> FS["FolderSession<br/>FileNode tree"]
    FC --> FI["FolderIndex<br/>all file paths"]
    FE["FolderExpansion<br/>saved open folders"] <--> FS
    FC --> FG["FolderGit<br/>git status"]
    FG --> Side
    FS --> SR["SidebarRows<br/>flat list of lines"]
    SR --> Side["FolderSidebar"]
    SR --> SF
    FI --> SF["SidebarFind"]
    FI --> Pal["Command palette"]
```

- `FolderSession` belongs to the window. All tabs of the window use it.
- `FileNode` reads the content of a folder when the user opens that folder. For a folder on this Mac, the read and the sort run on the main thread.
- `SidebarRows` is the visible part of the tree as one flat list, from top to bottom. A folder with thousands of files must not block the main thread, so these rules apply:
  - Each line (`SidebarLine`) is exactly one view: a file or a folder, the field of New File…, or the state of a folder on a host. SwiftUI then makes only the views near the visible area. Do not put the rows of a folder into the view of that folder.
  - The identifier of a line is also the target of `scrollTo`. Thus the list can scroll to a line that has no view yet.
  - `FolderSession.rows` keeps the list. It makes the list again after a change of `expanded`, of `generation` or of a value in `FileNode` that the list uses: the content, `isReading` and `problem`. `FileNode.changes` counts the changes of these values. If the list uses a new value of `FileNode`, count its changes too.
  - The sidebar does not observe a `FileNode`, so a change there does not draw the sidebar again. A change of `expanded` or `generation` does. Thus code that reads a folder again calls `treeChanged()`.
  - The line reads the git mark of its file from `FolderGit`, and the list does not. Thus a new answer of git draws only the rows near the visible area whose mark changes.
  - `FileRow` gets plain values and does not read the session while it draws. Thus an arrow key draws two rows again. `-KiriSidebarRowsTest` checks this and the number of views.
- `FolderIndex` reads all paths in the background for the palette and for find in the sidebar. It skips `.git`, `node_modules`, build folders and similar folders.
- `FolderWatcher` uses FSEvents. The tree reads only the changed folders again. The index, if it is in use, reads the whole folder again.
- The palette and the find of the sidebar also refresh the index when they open. The old index stays in use until the new one is ready.
- `SidebarMenu` has the context menu, New File and Rename.
- `FolderExpansion` opens the subfolders again that were open the last time, and saves the ones that are open. Each session has one. `ExpandedFolderStore` (KiriKit) keeps the paths.
  - The launch does not wait for it. After the first frame of the sidebar, it reads the saved list and the subfolders off the main thread. Then all of them open in one change, without animation.
  - `pending` contains the saved subfolders that are not open yet. A subfolder in a closed folder stays there until the user opens that folder. Kiri saves `pending` together with the open subfolders.
  - If the user opens or closes a folder during this work, the action of the user wins.
  - Changes from `FolderWatcher` in folders that are being read are applied after the subfolders open.
  - Settings ▸ Editor ▸ Reopen subfolders turns it off (`Prefs.reopenSubfoldersKey`). Then `FolderExpansion` reads nothing and saves nothing. `FolderExpansion.turn(on:)` deletes the saved list when the user turns it off. When the user turns it on again, Kiri saves the open subfolders of the open windows.
  - Two windows on one folder have separate open subfolders. Kiri saves the last change in either window. A window whose sidebar never showed, or that never connected to its host, does not change the saved list.
- **A folder on a host** uses the same session, tree and index. `RemoteTree` reads the folders over SFTP. `FolderIndex` runs `find` on the host, or reads each folder over SFTP if the host runs no commands. There is no `FolderWatcher`: the tree reads its open folders again when Kiri becomes active, after a change that Kiri makes, and with the refresh button.
  - `FolderExpansion` starts when `RemoteTree` has read the root. It reads at most 8 folders at a time. A folder opens when its content is there.
  - A folder that the host refuses stays closed. After a lost connection or Cancel, the folders stay in `pending`. Kiri reads them after the next successful read of another folder.

## 11. Commands, shortcuts and the palette

```mermaid
flowchart LR
    SC["ShortcutCommand<br/>all commands"] --> Store["ShortcutStore<br/>user changes"]
    Store --> Keys["Keys"]
    Keys --> Menu["KiriCommands<br/>menu bar"]
    Keys --> Tips["Tooltips"]
    Keys --> Help["Keyboard Shortcuts window"]
    Menu --> MC["MenuCommands<br/>reads the menu bar"]
    MC --> Pal["PaletteController"]
```

- The menu bar is the list of commands. `MenuCommands` reads the palette's rows from the menus, so a new menu item is in the palette automatically.
- `ShortcutCommand` names each command that can have a key. `ShortcutStore` stores only the keys that the user changed. `KeyCombo` and `ShortcutTable` in KiriKit parse keys and find conflicts.
- `PaletteController` has five modes: everything, commands only (`>`), go to line (`:`), languages, and places on a host (Open Remote, with `RemoteBrowser`).
- Menu actions go to `FrontEditor` to find the window and the tab in front.

To add a command, follow the steps in [App/AGENTS.md](App/AGENTS.md).

## 12. The `kiri` command

`App/CLI/kiri` is a POSIX shell script in the app bundle. `CLIInstaller` links `/usr/local/bin/kiri` to it.

```mermaid
sequenceDiagram
    participant T as Terminal
    participant S as kiri script
    participant D as Per-user temporary folder
    participant K as Kiri (KiriCLI)

    T->>S: kiri -w notes.md:12
    S->>D: Write the request file
    S->>K: open kiri://open?id=request.XXXX
    K->>K: Check the format of the id
    K->>D: Read and delete the request
    K->>K: Open the tabs
    loop Only with -w
        S->>D: Is the marker file there?
    end
    K->>D: Delete the marker when the tabs close
    S-->>T: Exit
```

- The URL has only the id of a request. A web page can open a `kiri://` URL, but it cannot write a request file. Thus it cannot make Kiri open a path.
- `KiriCLI` accepts input files and streams only from the request folder.
- `kiri host:/path` writes a line with the word `remote`. A file on this Mac with that exact name has priority.
- `kiri -` reads standard input. Short output becomes an untitled document. Longer output becomes a stream that the large-file viewer follows.
- `CommandLineHelp` in KiriKit has the help text of the app. A test compares it with `kiri --help`.

## 13. Themes, settings and motion

- `Honey.swift` has the design tokens. `HoneyThemes.swift` has the six themes. **`scripts/themes/make-themes.py` generates `HoneyThemes.swift`. Do not edit it by hand.**
- `ThemeController` watches the two theme preferences and sets `Honey.theme`. `ThemeFade` crossfades the windows. `ThemePreview` shows a theme without a change to the preference.
- `Prefs` in `Settings.swift` has the names and defaults of the preferences. Views read them with `@AppStorage`.
- `HoneyMotion` combines the Motion setting with the system's Reduce Motion. Each animation must use it.
- `ZoomGestures` has one event monitor for pinch and for scroll with ⌘. It sends the gesture to the nearest `ZoomTarget` around the pointer. The editor, a large file, a CSV table and an archive's list then change the text size of the app (`TextZoom`). Pictures, videos, PDFs, documents and diagrams zoom themselves.

## 14. Telemetry, feedback and updates

| Type | Service | Notes |
|---|---|---|
| `Telemetry` | Vaka (`https://vaka.hellman.cloud`) | Crash reports and usage counts, each with its own switch in Settings. A launch with a `-Kiri…` argument sends nothing |
| `FeedbackWindow` | Vaka | The user's note, plus an email address and a screenshot if the user adds them. The address is only in the feedback, never in an event or in the preferences |
| `FeedbackAsk` | None | Asks "What is missing in Kiri?" one time, over the editor. The answer goes through `FeedbackWindow`, with the tag `prompt = missing` |
| `Updater` | Sparkle, from GitHub releases | Checks once a day. The feed and the disk image must have a valid signature |
| `WhatsNew` | None | Shows the bundled release notes once after an update |

`FeedbackAskPlan` in KiriKit has the rules of the question. It counts the days on which a file opens, also a file on a host. On the third day, `FeedbackAsk` waits 20 s after a file opens. Then it shows the question if the moment is suitable. If not, the next file that opens tries again. The question counts as asked when it shows, so it never shows two times.

**Rule:** never send file names, paths, host names or text. Kiri does not report files or folders on hosts. When you add or change an event, update the table in `site/privacy.html` in the same pull request.

## 15. Concurrency

The app targets use Swift 6 with the main actor as the default isolation. Code that runs elsewhere is marked `nonisolated` or `@concurrent`. KiriKit has no default isolation.

| Work | Where it runs | How the result returns |
|---|---|---|
| Typing, layout, drawing, reading and writing documents | Main thread | – |
| Tree-sitter parsing | Queue `se.hellsoft.kiri.syntax`, one for each editor | A snapshot with a version. An old version is not used |
| Python language server | Serial queue `se.hellsoft.kiri.python` and subprocess pipes | The main thread checks the tab, document and version |
| Find in long texts | Queue `se.hellsoft.kiri.find` | Matches. A cancel token stops an old search |
| Line count and search in large files | Queue `se.hellsoft.kiri.large-file` and all cores | Progress and results in steps |
| Markdown, a calendar or a mail to HTML | Detached task | HTML for the web view |
| The symbols of a program | Queue `se.hellsoft.kiri.program` | A list, or the reason that there is none. A cancel token stops an old reading |
| Fonts, certificates, MIDI files and RTF | A global queue | The content. A number stops an old answer |
| CSV text to a table, sort, filter, value lists, and the width of a column | Detached task. The filter also uses all cores | A new `TableContent`. A cancel token stops an old one |
| Git | Subprocess, off the main thread | Parsed result for the tab or the repository |
| Files on a host | ssh subprocesses. `SSHConnection` is an actor, `SFTPClient` has a lock. Detached tasks | `OnMain.run`, which also works while the app quits. An attempt number stops an old answer |
| Copy of a followed log | The reading thread of the channel writes the file | The size check of `LargeFileViewer` |
| Keychain | Queue `se.hellsoft.kiri.keychain` | `OnMain.run` |
| Folder index | Background task | Paths for the palette and for find |
| Saved open subfolders on this Mac: the list and their content | `@concurrent` functions | One change of the tree |
| Pictures | Decoded off the main thread | An image for the viewer |
| The check of a document of Office or iWork, and the search for missing parts | `@concurrent` functions | The problem or the notice, or none. The task is canceled when the tab closes |
| Reading and unlocking a PDF | Queue `se.hellsoft.kiri.pdf`, one for each file | The open document. A cancel token stops an old reading |

Rules:

- Give background work an immutable copy of the text. Never give it the text storage.
- When a result returns, check that it still belongs to the current text, file or tab. If it does not, ignore it.
- Code on a dispatch queue returns with `DispatchQueue.main.async` and `MainActor.assumeIsolated`.

## 16. Stored data

| Data | Location |
|---|---|
| Settings (`Prefs`) | `UserDefaults` of `se.hellsoft.kiri` |
| Last Python server executable path | `UserDefaults`, key `pythonLanguageServer` |
| Selected virtual environment path by Python project root | `UserDefaults`, key `pythonVirtualEnvironments` |
| Changed shortcuts | `UserDefaults`, key `keyboardShortcuts` |
| The question for feedback: number of days, last day, asked | `UserDefaults`, keys `feedbackAskDays`, `feedbackAskLastDay` and `feedbackAsked`. Kiri does not send the first two |
| Position in each file, and page and zoom of each PDF | `UserDefaults`, key `KiriFilePositions`. The key of an entry is the SHA-256 hash of the path |
| Open subfolders of each folder | `UserDefaults`, key `KiriExpandedFolders`. The key of an entry is the SHA-256 hash of the folder's path. The entry contains relative paths in plain text. Kiri deletes the list when the user turns off Reopen subfolders |
| Last file or folder | `UserDefaults`, key `KiriLastOpened` |
| Recovery copies | `~/Library/Autosave Information` |
| Restored windows | The saved state of AppKit |
| Crash reports and feedback that wait | `~/Library/Application Support/<bundle id>/Vaka` |
| Requests of the `kiri` command | `kiri-cli/` in the per-user temporary folder |
| Recent files and folders on hosts | `UserDefaults`, key `KiriRemoteRecents` |
| Place of a recovery copy whose file is on a host | The extended attribute `se.hellsoft.kiri.remote` of the copy |
| Passwords and passphrases with Remember | The Keychain of the user, service `se.hellsoft.kiri.ssh` |
| Sockets for ssh and `kiri-askpass` | A private folder (0700) in the per-user temporary folder, while Kiri runs |
| Copies of followed logs from hosts | `kiri-logs/` (0700, files 0600) in the per-user temporary folder, while the tab is open |

Kiri never writes extra files beside the user's files on this Mac. On a host, a save uses the temporary file `.kiri-xxxx` beside the file and then deletes it.

## 17. Security and privacy boundaries

Kiri opens files that the user did not write. Treat their content as untrusted.

| Boundary | Protection |
|---|---|
| Markdown preview | The scripts of the file never run. `RawHTML` cleans the HTML. The content security policy starts with `default-src 'none'`. The web view stores nothing |
| Pictures from other places | Kiri does not load them until the user accepts. The setting has Ask, Always Deny and Always Allow |
| Files that the preview asks for | `PreviewFiles` serves only pictures (up to 64 MB) and the Nunito font through the `kiri-preview:` scheme. A picture outside the folder needs the user's permission |
| Mails | The same page and rules as the Markdown preview. The scripts, forms and frames of a mail are removed. Pictures from the internet wait for the user |
| Programs, fonts, certificates and other files that Kiri reads itself | The readers check each offset, size and count, and have limits. The unit tests give them damaged files. A program never runs. Fonts go to CoreText, which is part of macOS |
| Links in a preview | A link that opens another app, or a program, asks first (`DocumentLink`) |
| PDFs | Kiri never changes a signed, encrypted or restricted PDF. It writes no user name into an annotation. A web link opens in the browser. A link to a file or an app asks first. Scripts, forms to send, programs and print commands of the PDF never run. Kiri respects the copy permission. It never stores a password |
| Documents of Office and iWork | Quick Look draws them, and macOS decides what it loads. In tests it loaded no picture and no template from the network. A web link opens in the browser without a question. Links to files, to mail and to other apps did nothing. Kiri cannot check a link before it opens, because the public API has no call for it. An iWork file from before 2013 shows a PDF in another process: `DocumentShield` takes all clicks on it. Kiri does not get the password |
| Mermaid diagrams | DOMPurify cleans the result. The page shows it as an image |
| Git | No file-system monitor, no text conversion programs, no filters, no server, no signature programs and no prompts from the repository's configuration. See section 9 |
| Python LSP | The user selects a trusted local executable and starts it per project. It receives the paths and unsaved text of open Python files in the project. Kiri rejects server requests to edit the workspace. It never uses a project file to select a server. The server may run the interpreter of a virtual environment the user selects |
| Hosts | ssh of macOS checks the key of the host. Kiri shows the fingerprint of a new host and refuses a changed key. A host name cannot start with `-`, and `--` comes before it. Each path in a script is quoted. Agent, X11 and port forwarding are off. Kiri never writes to `~/.ssh/config` |
| Text from a host | SFTP messages have a size limit. Kiri ignores text that the shell of the host prints first. Control characters are removed from messages |
| Passwords for hosts and sudo | In memory until Kiri quits, or in the Keychain with Remember. Kiri keeps a password or a passphrase only when it is sure that ssh or sudo accepted it. ssh asks again for a wrong one, up to `NumberOfPasswordPrompts` (`ssh -G`). If there are jump hosts (`ProxyJump`), the smallest number counts. Thus Kiri does not keep the answer to the last try. It never keeps a one-time code. `kiri-askpass` reaches Kiri only through a socket in a private folder |
| Files opened with sudo | No recovery copy. The copy of a followed log is in a private folder and Kiri deletes it when the tab closes |
| `kiri://` URL | Only the id of a request that the script wrote. See section 12 |
| Archives | Kiri reads only the list. It does not unpack files |
| Updates | Signed feed, signed disk image, notarized app |
| Crash reports, analytics and feedback | They go over HTTPS to `vaka.hellman.cloud`, a name under a domain of Hellman Software. Never use a name under a shared domain of a hosting service, because another person could claim it later. The release workflow stops if `VAKA_URL` and `Telemetry.endpoint` are different |
| Dependencies | Locked to commits. A moved tag does not change the build |

To report a vulnerability, see [SECURITY.md](SECURITY.md).

## 18. Limits and timings

These values are in the code. Search for the name before you change one, and correct this table.

| Limit | Value | Where |
|---|---|---|
| A file opens in the large-file viewer | 50 MB | `KiriDocument` |
| Tree-sitter limit, then the fallback lexer | 10 MB | `SyntaxHighlighter` |
| Package metadata read per distribution | First 64 KiB | `PythonEnvironment` |
| Python LSP text / typing pause | 1,048,576 UTF-16 units / 250 ms | `EditorPython` |
| LSP header / body | 8 KiB / 8 MiB | `LSPFraming` |
| LSP initialization / shutdown timeout | 15 s / 2 s | `PythonLanguageServer` |
| Python diagnostic hover delay / maximum tooltip width | 140 ms / 480 pt | `PythonUnderlines` |
| LSP menu | First 100 diagnostics, 250 characters each | `EditorStatusBar` |
| Time limit for one parse | 2 s | `SyntaxEngine` |
| Find on the main thread | 300,000 UTF-16 units | `FindController` |
| Find matches and Python underline segments in the visible area | 3,000 each | `EditorMarks`, `PythonUnderlines` |
| Text that Kiri reads to find the indentation | 65,536 UTF-16 units or 200 indented lines | `IndentStyle` |
| Indentation again after typing stops | 0.3 s | `EditorController` |
| Largest `.editorconfig` / longest pattern in it | 128 KB / 1,024 characters | `EditorConfig` |
| Matches kept for a large file | 1,000,000 | `LargeFileSearch` |
| Characters shown of one line in a large file | 10,000 | `LargeFile` |
| Columns of a CSV table | 16,384 | `CSVTable` |
| Text shown of one cell | 1,000 bytes | `CSVTable` |
| Rows that give the first column widths | 300 | `TableMeasure` |
| Values in the list of a filter panel | 1,000. The search reaches all | `TableFilterPanel` |
| Width of a column: first / after a double-click on its edge | 44 to 360 pt / up to 1,200 pt | `TableMeasure` |
| A preview beside the text follows after typing stops | 0.15 s | `TextPreview` |
| Size check of a followed file | 0.25 s | `LargeFileViewer` |
| Largest PDF that Kiri keeps in memory, and can annotate | 256 MB | `AnnotationLimit` |
| Largest PDF with a recovery copy | 50 MB | `KiriDocument` |
| Marked matches on one page of a PDF | 2,000 | `PDFViewer` |
| Read a PDF again after a failure while another program writes it | 0.3, 0.7, 1.5 and 3 s | `PDFFile` |
| Wait before a document that quickly follows another | 0.3 s | `DocumentViewer` |
| Zoom of a document | 50% to 400% | `DocumentViewer` |
| Symbols that Kiri lists of one program | 1,000,000 | `ProgramFile` |
| Events in the preview of a calendar | 2,000 | `CalendarPage` |
| The compressed or unpacked list of a 7z / of a package | 128 MB / 64 MB | `SevenZip`, `InstallerPackage` |
| A font / a certificate / a MIDI file that Kiri reads | 512 MB / 16 MB / 64 MB | `FontViewer`, `CertificateViewer`, `MIDIFile` |
| Pictures of a mail in its preview, together | 64 MB | `MailPage` |
| Files that Kiri lists of one archive | 1,000,000 | `ArchiveReader` |
| Rows and columns of a sheet that Quick Look shows | 4,096 and 256 | `DocumentGaps` |
| Search for missing parts of an `.xlsx` | 256 MB of XML, 3 s | `DocumentGaps` |
| Files in the folder index | 20,000 | `FolderIndex` |
| File positions kept | 500 | `FilePosition` |
| Open subfolders kept for one folder. The ones nearest to the top stay | 100 | `ExpandedFolders` |
| Folders with open subfolders kept. The one with the oldest use goes first | 50 | `ExpandedFolders` |
| Open subfolders are saved after the last change | 1 s | `FolderExpansion` |
| Saved subfolders of a host that Kiri reads at a time | 8 | `FolderExpansion` |
| Recovery copy after an edit | 5 s | `KiriAppDelegate` |
| Days of use before the question for feedback / pause after a file opens | 3 / 20 s | `FeedbackAskPlan` |
| Git time limit | 20 s | `GitRunner` |
| Pause between two runs of `git status` | 1 s, or 5 times the last run | `FolderGit`, `RepositoryState` |
| Part of a log on a host that shows first | 10 MB | `RemoteLog` |
| Free disk space that must stay after Load Whole File | 500 MB | `RemoteCopy` |
| A lost connection to a host is known after | 10 to 15 s | `SSHCommand` |
| The shared connection stays after its last use | 60 s | `SSHCommand` |
| Content comparison before a save on a host | 1 MB | `RemoteVersion` |
| Output of `find` on a host, then SFTP | 8 MB | `RemoteTree` |
| Time for sudo to answer | 20 s | `SSHConnection` |
| Recent places on hosts | 20 | `RemoteRecents` |
| Blame again after typing stops | 0.8 s | `EditorBlame` |
| Text zoom | 60% to 300% | `TextZoomScale` |
| Sidebar width | 180 to 400 pt | `SidebarLayout` |
| Smallest width of an editor beside the sidebar or in a split | 220 pt | `SidebarLayout` |

## 19. Tests, CI and releases

There are two kinds of tests. [docs/TESTING.md](docs/TESTING.md) has the details.

- **Unit tests** in `KiriKit/Tests`. They run with `swift test` on macOS and on Linux.
- **Self-tests** in `App/Kiri/*SelfTest.swift`. They run inside the real app with a `-Kiri…Test YES` argument. Release builds do not contain them.

```mermaid
flowchart TD
    PR["Pull request"] --> CI["ci.yml<br/>lint, linux, macos"]
    CI --> Main["main"]
    Main --> Night["nightly.yml<br/>universal Release build"]
    Main -- "site/ or docs/promo/ changed" --> Pages["pages.yml<br/>kiri.hellsoft.se"]
    Main -- "tag vX.Y.Z" --> Prep["release.yml<br/>prepare"]
    Prep --> Build["build<br/>no secrets"]
    Build --> Sign["sign<br/>waits for approval"]
    Sign --> Pub["publish<br/>GitHub release, appcast"]
    Pub --> Sym["symbols<br/>dSYMs to Vaka"]
    Pub -. "Sparkle reads the appcast" .-> Users["Installed copies"]
```

[docs/RELEASING.md](docs/RELEASING.md) describes each step.

The website is the static folder `site/`. Three scripts in `scripts/promo` make its images (`promo.mjs`), its clips (`videos.sh`) and its press kit (`press-kit.sh`). `pages.yml` runs `press-kit.sh` before it publishes, so the zip is not in git. [site/AGENTS.md](site/AGENTS.md) describes them. The site counts visits with Vaka (`site/analytics.js`), without cookies and without storage in the browser.

No script makes `docs/promo/ad.webp`, the animated picture at the top of the README: it is the 20-second ad, 1280 pixels wide at 15 frames per second. GitHub does not play an MP4 file from the repository in a README.

## 20. Where to change what

| Task | Start here |
|---|---|
| Add a menu command or a key | `Shortcuts.swift`, `ShortcutStore.swift`, `KiriCommands.swift` |
| Add a language | `KiriKit/Package.swift`, `SyntaxEngine.swift`, `KiriSyntax/Queries`, `Language.swift` |
| Change how a file opens | `KiriDocument.swift`, `TextFile.swift`, `MediaKind.swift` |
| Add a read-only viewer | `MediaViewer.swift` (protocol `MediaContent`), `MediaKind.swift` |
| Change tabs or the split | `WindowTabs.swift`, `EditorPanels.swift`, `TabLayout.swift`, `SplitLayout.swift` |
| Change the folder sidebar | `FolderSidebar.swift`, `SidebarRows.swift`, `FolderGit.swift`, `FolderExpansion.swift`, `SidebarMenu.swift`, `SidebarFind.swift`, `RemoteTree.swift` |
| Change the status bar | `StatusBar.swift`, `StatusText.swift` |
| Change the indentation | `Indentation.swift`, `EditorConfig.swift`, `EditorView.swift` |
| Change the Markdown page | `KiriMarkdown/MarkdownHTML.swift`, `KiriMarkdown/Web/` |
| Change the CSV table | `CSVTable.swift`, `TableOrder.swift`, `TableColumn.swift`, `TableFilter.swift`, `TableFilterPanel.swift`, `TablePreview.swift`, `TableView.swift`, `TableBody.swift`, `TableHeader.swift` |
| Add a preview of a text | `TextPreview.swift` |
| Add a setting | `Settings.swift` (`Prefs` and the pane) |
| Add or change a color | `Honey.swift`, then `scripts/themes/make-themes.py`, then `docs/DESIGN.md` §3 |
| Change the terminal command | `App/CLI/kiri`, `KiriCLI.swift`, `CommandLineHelp.swift` |
| Change files on a host | `RemoteFile.swift`, `RemoteHost.swift`, `RemoteTree.swift`, `RemoteLog.swift`, `KiriKit/Sources/KiriKit/Remote/` |
| Add an analytics event | `Telemetry.swift`, `site/privacy.html` |
| Change a dependency | `App/project.yml` or `KiriKit/Package.swift`, then `scripts/packages.sh update` |

## How to keep this file correct

Update this file in the same pull request when you:

- add, remove, rename or move a module, a main type or a file that this document names;
- change a data flow, a diagram, a thread or a queue;
- change where Kiri stores data, or what it sends;
- change a limit or a timing in section 18;
- add a dependency, a CI job or a release step.

Update the root [README.md](README.md) in the same pull request when a change affects what the user sees, a shortcut, the command line or the build.

Write in Simplified Technical English: short sentences, active voice, one term for one thing. Describe the current state, not the history. Do not copy code into this file. Name the type or the file instead.
