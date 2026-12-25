# Testing

Kiri has two kinds of tests:

- **Unit tests** of the KiriKit package. They are fast and need no window.
- **Self-tests** in the app. They start the real app and send events through its event loop.

[ARCHITECTURE.md](../ARCHITECTURE.md#19-tests-ci-and-releases) shows where the tests run in CI.

## Unit tests

```sh
cd KiriKit && swift test
```

`KiriKitTests` and `KiriMarkdownTests` run on macOS and Linux. `KiriSyntaxTests` runs only on macOS.

| Subject | Test file |
|---|---|
| Color tokens, contrast, themes, the Save button's shape | `HoneyTests` |
| Encodings, line endings, line index, languages, fallback lexer | `DocumentModelTests` |
| Find and replace | `TextSearchTests` |
| Find in a PDF | `PageSearchTests` |
| Marks on a PDF: colors, corners, limits, signatures, the check of a saved file | `PageMarksTests` |
| Notes and text boxes on a PDF: the style in the file, formatted text, places on turned and cropped pages | `PageNotesTests` |
| The lines of the pen: smooth, few points, the edge of the page, how near a click is | `PageInkTests` |
| The font lengths that macOS leaves out of a PDF | `PDFFontLengthsTests` |
| Toggle Comment | `CommentToggleTests` |
| Multi-line editing | `MultiCaretTests` |
| CSV: records, cells, quotes, the separator, copied text; and speed | `CSVTableTests` |
| CSV: numbers, and the sort | `TableOrderTests` |
| CSV: conditions, value lists, and the rows that pass the filters | `TableFilterTests` |
| Palette matching | `FuzzyMatchTests` |
| Language picker search | `LanguageSearchTests` |
| Key combinations and the shortcut table | `KeyComboTests` |
| Tab names and widths | `TabLayoutTests` |
| Split window arithmetic | `SplitLayoutTests` |
| Sidebar width | `SidebarLayoutTests` |
| The macOS setting for a double-click on a title bar | `TitleBarActionTests` |
| Find in the sidebar | `SidebarSearchTests` |
| Folder changes from outside Kiri | `FolderChangesTests` |
| Kept open folders of the sidebar | `ExpandedFoldersTests` |
| File icons | `FileIconTests` |
| Large files: index and search | `LargeFileTests` |
| File kinds and archives | `MediaTests` |
| 7z archives and installer packages, also damaged ones; fonts and certificates by their first bytes | `PackedListTests` |
| Certificates and provisioning profiles, also damaged ones | `CertificateFileTests` |
| The bytes of a file: reading, changing, finding, saving | `HexFileTests` |
| Programs and libraries of macOS, Linux and Windows, also damaged ones | `ProgramFileTests`. `ProgramFixtures` has the files |
| The list of symbols: filter and sort | `SymbolListTests` |
| MIDI files, and the colors of patches, batch files, PowerShell, calendars and mails | `MIDIFileTests` |
| Documents of Office and iWork: their formats, damaged and old files | `OfficeDocumentTests` |
| Missing rows, columns and charts of a document, also in damaged files | `DocumentGapsTests` |
| Kept file positions, and pages of PDFs | `FilePositionTests` |
| Files on a host: SFTP messages, and a server that answers incorrectly or slowly | `SFTPClientTests` |
| Files on a host: places, quoting, questions of ssh, names in `ssh_config`, scripts | `RemoteTextTests` |
| Files on a host: reading, saving, conflicts, the shared connection, sudo, following a file. They start `scripts/test-sshd.sh` | `RemoteHostTests` |
| Git blame parser | `GitBlameTests` |
| Git changes | `GitChangesTests` |
| Git branch and uncommitted changes | `GitStateTests` |
| Git marks of the sidebar: what git writes, folders, colors, 20,000 files | `GitStatusTests` |
| Filters that a repository names | `GitFiltersTests` |
| Status bar texts | `StatusTextTests` |
| LSP message lengths, fragments and invalid input | `LSPFramingTests` |
| Virtual environment validation, package metadata in files and directories, and sorting | `PythonEnvironmentTests` |
| Python server arguments, environment checks at startup, server capabilities, word completion filters, shared workspaces, document versions, diagnostic routing, concurrent lookups, reopening files and shutdown | `PythonLanguageServerTests` |
| Indentation: reading it from a text, and the order of its sources | `IndentationTests` |
| `.editorconfig`: patterns, sections, nearer files | `EditorConfigTests` |
| Text zoom | `TextZoomScaleTests` |
| Release notes | `ReleaseNotesTests` |
| The question for feedback: days, time zones, a wrong clock, each reason not to ask. The email address in the form | `FeedbackAskTests` |
| Command line help, compared with `kiri --help` | `CommandLineHelpTests` |
| Markdown to HTML | `MarkdownHTMLTests` |
| Front matter | `FrontMatterTests` |
| Calendars: dates, time zones, how an event repeats | `CalendarPageTests` |
| Mails: parts, encodings, attachments, safety | `MailPageTests` |
| Safety of the preview: links, pictures, raw HTML | `PreviewSafetyTests` |
| Tree-sitter highlighting | `SyntaxTests` |

The scripts have tests in `scripts/tests`. The `linux` job in CI runs them.

## Self-tests

Debug builds contain the self-tests. A Release build contains them only with `SWIFT_ACTIVE_COMPILATION_CONDITIONS=KIRI_SELFTEST`.

```sh
Kiri.app/Contents/MacOS/Kiri <file> -Kiri<Name>Test YES -ApplePersistenceIgnoreState YES
```

- **The last argument is necessary.** It stops AppKit from restoring your windows and unsaved documents into the test. It also puts the recovery copies of the test in the temporary folder. A launch with a `-Kiri…` flag refuses to run without it.
- Each check prints `SELFTEST PASS …` or `SELFTEST FAIL …`. The run ends with `SELFTEST DONE`.
- A self-test does not change your saved preferences, and it sends no telemetry.
- `<file>` can be any small file, unless the table says something else.

| Flag | Subject |
|---|---|
| [`-KiriSelfTest`](#-kiriselftest) | Typing, saving, recovery, revert, `kiri -w` |
| [`-KiriBehaviorTest`](#-kiribehaviortest) | The main window and its features |
| [`-KiriPaletteTest`](#parts-of--kiribehaviortest) | Command palette, language picker, Go to Line. Use the Swift sample described below. |
| [`-KiriSidebarTest`](#parts-of--kiribehaviortest) | Folder sidebar |
| [`-KiriSidebarRowsTest`](#-kirisidebarrowstest) | Folder sidebar with thousands of files |
| [`-KiriSidebarGitTest`](#-kirisidebargittest) | Git marks of the folder sidebar |
| [`-KiriSettingsTest`](#parts-of--kiribehaviortest) | Settings ▸ General |
| [`-KiriPositionTest`](#parts-of--kiribehaviortest) | Kept file positions |
| [`-KiriReopenTest`](#parts-of--kiribehaviortest) | The last file or folder, Open Recent |
| [`-KiriShortcutsTest`](#-kirishortcutstest) | Settings ▸ Shortcuts |
| [`-KiriBlameTest`](#-kiriblametest) | Git blame |
| [`-KiriChangesTest`](#-kirichangestest) | Git changes |
| [`-KiriBranchTest`](#-kiribranchtest) | Git branch |
| [`-KiriTitleBarTest`](#-kirititlebartest) | A double-click on the top bar |
| [`-KiriPythonTest`](#-kiripythontest) | Python diagnostics and Control-click with ty, Pyright or Basedpyright |
| [`-KiriIndentTest`](#-kiriindenttest) | Tab, ⇧Tab and the indentation of a file |
| [`-KiriMultiCaretTest`](#-kirimulticarettest) | Multi-line editing |
| [`-KiriSplitTest`](#-kirisplittest) | Side by side |
| [`-KiriMarkdownTest`](#-kirimarkdowntest) | Markdown preview. Needs a special Markdown file |
| [`-KiriTableTest`](#-kiritabletest) | CSV files as a table |
| [`-KiriViewerTest`](#-kiriviewertest) | Pictures, videos, archives, SVG |
| [`-KiriHexTest`](#-kirihextest) | The hex view, and changing bytes |
| [`-KiriProgramTest`](#-kiriprogramtest) | The symbols of programs |
| [`-KiriFormatsTest`](#-kiriformatstest) | MIDI, calendars, mails, fonts, 7z, pkg, RTF, certificates |
| [`-KiriDocumentTest`](#-kiridocumenttest) | Word, Excel, PowerPoint and iWork documents |
| [`-KiriPDFTest`](#-kiripdftest) | PDFs |
| [`-KiriPDFAnnotateTest`](#-kiripdfannotatetest) | Marks, notes, text boxes and drawings on a PDF, and saving it |
| [`-KiriLargeFileTest`](#-kirilargefiletest) | Large files |
| [`-KiriRemoteTest`](#-kiriremotetest) | Files, folders and logs on a host. Use `scripts/test-remote.sh` |
| [`-KiriFeedbackTest`](#-kirifeedbacktest) | Send Feedback |
| [`-KiriFeedbackAskTest`](#-kirifeedbackasktest) | The question "What is missing in Kiri?" |
| [`-KiriWhatsNewTest`](#-kiriwhatsnewtest) | What's new. Needs a notes file and no `<file>` |
| [`-KiriPerfTest`](#-kiriperftest) | Cost of typing, scrolling and find. Use a large file |
| [`-KiriRelaunchTest <phase>`](#-kirirelaunchtest) | What only a second launch shows |

### `-KiriSelfTest`

- Typing through the event loop, the unsaved state, undo, revert, and highlighting after a revert.
- A save writes the exact bytes. It keeps files of all types in place.
- Nothing changes the file before a save: not its bytes, its date or its inode, also after an autosave.
- The recovery copy: Kiri writes it automatically, outside the folder of the file. Save, Revert and close delete it.
- The close question: Cancel, Don't Save and Save.
- Revert to Saved, a file that another program changed (also one that gets much shorter while its end shows), Save on an untitled document, and File ▸ Open Recent.
- `kiri -w` waits through Cancel, Save, Don't Save and a cancelled quit.

### `-KiriBehaviorTest`

- **Focus** at launch.
- **Find bar:** the Edit ▸ Find keys, the count, next and previous, highlights, Replace and Replace All with undo, and Return, Tab and Escape in the field.
- **Status bar:** the names of its items, the position button, a width that stays the same when the caret moves, and the fade while you type and scroll.
- **Save button:** it saves, and its text and shape follow the unsaved changes.
- **Tabs:** open, select and close. A file that opens makes no window. The strip follows edits, saves and renames.
- **Menus** act on the window in front: Find, Save, Revert to Saved.
- **Toggle Comment** (⌘/): comment, uncomment, undo, the selection. It is off for plain text.
- **Help windows:** Keyboard Shortcuts (⌘?) and Help ▸ Command Line Tool.
- **Drag and drop** of files, folders and text on the text, the tab strip and the sidebar, also in a window that is not in front.
- **Theme crossfade:** it starts, a second change replaces it, and it ends, also if the window closes. With reduced motion there is none.
- **Theme preview** (`ThemePreview`): a theme shows but is not saved.
- **First-run hint:** only in a new untitled document. It goes away with the first key and does not return after undo. Its lines have names and react to clicks.
- **Wrapping** of lines.
- The parts below, and the tests for blame and changes.

### Parts of `-KiriBehaviorTest`

Each of these flags runs one part alone.

**`-KiriPaletteTest`**

Use a temporary `sample.swift` with LF line endings. Put `let name = "Kiri"` on the first line and `print(name)` on the next 20 lines. The test needs Swift commands, the word `name` and a position at line 12, column 7.

- The keys ⌘K, ⌘P and ⌘L. The palette and the find bar are never open together.
- The rows from the menu bar, and the menu items that the palette leaves out.
- Typing, the arrows, Return and Escape. After a command the keyboard is in the editor again.
- Files, tabs and recent files.
- A theme, an appearance and a language show while they are selected. Nothing is saved.
- The language picker with ⌃⌘L and from the status bar: all languages, search by name, extension and file name, the preview, Escape and Return. ⌘K changes it into the palette.
- Go to Line: the preview, Return, Escape, and a deleted colon.

**`-KiriSidebarTest`** (uses its own folder in the temporary folder)

- The preview tab: one tab for many files. The title and the text change together. Each action that keeps the tab. Find and Go to Line across a change. What VoiceOver reads.
- Find: ⌘F, ⌘G and ⇧⌘G go to the sidebar only when it has the keyboard. A match in a closed folder opens it. The order, and the wrap at the ends. The arrows, Return and Escape in the field.
- The marks on open, previewed and unsaved files.
- The position of the keyboard when a folder window opens.
- The context menus: their items and when they are off, both Copy items, New File…, Rename…, refused names, and Open in New Window. The test never selects Reveal in Finder.
- The edge: a drag, the limits, a narrow window. The width is remembered but not saved in the preferences.
- Files that another program creates, renames or deletes.
- The subfolders that open again with their folder, as the accessibility tree shows them: after a close, with a deleted subfolder, and in two windows. During the read: a folder that the user opens and closes, a new file on the disk, find, New File… and Refresh. The setting Reopen subfolders: off, off during the read, and on again. The test saves nothing in the preferences.

**`-KiriSettingsTest`**

- The six groups.
- The switch Reopen subfolders.
- The theme swatches: a theme shows under the pointer or the keyboard, and the chosen theme comes back. A press selects one. The window closes with the pointer on a swatch.
- The Font menu has only monospaced families. The open window follows a new font. A missing font becomes SF Mono.

**`-KiriPositionTest`**

- A file opens again at its selection and top line. The key is a hash of the path.
- `kiri file:12` has priority over the kept position.
- A tab that never showed does not change the kept position of its file.
- The preview tab keeps the position of each file.

**`-KiriReopenTest`**

- Kiri notes a folder window as its folder and the file in front. An untitled tab does not change this.
- Items that are gone are ignored. Reopen at launch can be off.
- Open Recent lists five items with their symbols. A folder opens in a folder window. The palette does the same.

### `-KiriShortcutsTest`

- Each command is a menu item with the key from the store. The keys that you cannot change belong to macOS.
- A changed key works immediately and the old key does nothing. This includes commands that had no key, and commands whose key is removed.
- Help ▸ Keyboard Shortcuts and the tooltips follow.
- ⌘1 and ⌘2 change the pane. The keyboard is in the search field. Search by name, menu and key. ↑, ↓ and Return.
- Recording: a free key is accepted. For a key of another command, Kiri asks, and Return moves it. Kiri refuses keys that type text and keys that macOS or Kiri keep. It asks about ⌃A. Escape cancels and does not close the window. ⌘W is recorded and does not close the window. Delete removes the key. Return restores the default.
- A shared key is marked on both rows, and the conflicts filter shows them. Reset All.

| Picture flag | Effect |
|---|---|
| `-KiriSettingsPane shortcuts` | Shows the pane |
| `-KiriShortcutsQuery <text>` | Fills the search field |
| `-KiriShortcutsSelect <command>` | Selects a row |
| `-KiriShortcutsRecord <command>` | Starts to record. Add `-KiriShortcutsPress <key>`, with the key as stored, for example `cmd+g` |
| `-keyboardShortcuts '{save = "ctrl+cmd+j";}'` | Starts with changed keys |

### `-KiriBlameTest`

The test makes its own repository in the temporary folder. It is also part of `-KiriBehaviorTest`.

- View ▸ Git Blame (⌃⌘B) is available only for a file in a repository, and it is off at first.
- The column shows the author, email, date and summary of each line. The menu item has a tick, and the button in the top bar has its name.
- An edited line shows as not committed immediately. An added line moves the lines below it. Git runs again when typing stops. Undo works.
- The card for the line of the caret (⌥⌃⌘B): the full message and what VoiceOver reads. It opens sideways and then down, or immediately with Motion: Off. Escape closes it.
- The card for the line under the pointer: the next line shows immediately, and the card goes away with the pointer.
- Another tab has its own setting. A new file has only uncommitted lines.

| Picture flag | Effect |
|---|---|
| `-KiriBlameShow YES` | Turns the column on |
| `-KiriBlameCard <line>` | Shows the card of a line |
| `-KiriBlameCardSnapshot <png>` | Draws the card to a file |
| `-KiriBlameCardSlow <factor>` | Opens the card slower |

### `-KiriChangesTest`

The test makes its own repository in the temporary folder. It is also part of `-KiriBehaviorTest`.

- A committed file has no marks, also with CRLF in the commit. Next Change is then off.
- Changed, added and deleted lines get their marks while you type.
- Next Change and Previous Change (⌃⌥↓, ⌃⌥↑) go around all changes.
- The peek (⌥⌃⌘C): the committed line, the title, the position and what VoiceOver reads. Next Change moves it. Escape or Show Change closes it. A click on a marked row opens it.
- Revert is one edit with the name Revert Change, and Undo restores it. When all changes are reverted, the text is the committed text.
- View ▸ Git Changes off and on. There are no marks for an untracked file or a file outside a repository.

`-KiriChangesPeek <line>` opens the peek of a line for a picture.

### `-KiriBranchTest`

The test makes its own repositories in the temporary folder. It is also part of `-KiriBehaviorTest`.

- The top bar has the branch of the file, without a dot.
- These changes outside Kiri show: a changed file, a commit, a checkout, a new file and a detached HEAD. An ignored file is no change. A save in Kiri shows too.
- A file outside a repository has no branch. The branch comes back with the first tab.
- No program that the configuration of the repository names runs: for the branch, the changes, blame and the message of a commit.
- A long name is shortened. The narrow form has only the symbol and the dot.

### `-KiriSidebarGitTest`

The test makes its own repository in the temporary folder. It is also part of `-KiriBehaviorTest`.

- The marks of a changed, an added, an untracked and a conflicting file, and of the folders that they are in. A deleted file marks its folder.
- Git does not run a filter that the configuration of the repository names.
- What VoiceOver reads for a file and for a folder.
- The marks follow a change on the disk and a commit.
- View ▸ Git Changes off and on. A folder outside a repository has no marks.

### `-KiriTitleBarTest`

The window must not be covered. The test is also part of `-KiriBehaviorTest`. It does not change the setting of macOS.

- A double-click on the empty part of the top bar zooms the window, and another one brings the size back. With Fill, another one leaves the window filled, as macOS does.
- With Do Nothing, the window stays as it is. With Minimize, it goes to the Dock.
- One click changes nothing.

### `-KiriPythonTest`

Set `KIRI_TEST_PYTHON_SERVER` to the absolute path of a trusted `ty`, `pyright-langserver` or `basedpyright-langserver` executable. Launch the test build with a temporary text file, `-KiriPythonTest YES -ApplePersistenceIgnoreState YES`.

The test opens a temporary Python file in the editor and starts the server explicitly. It checks UTF-16 positions, completion support and diagnostic underlines. It moves the pointer onto a diagnostic and checks that the tooltip opens promptly, leaves focus and clicks in the editor and stays open over the same word. It checks that moving off the word hides the tooltip and an edit cancels a pending tooltip. It sends Control-clicks through the window to find a local definition, then follows imports from `test file.py` to `helper.py` to `kiri_values/__init__.py`. It closes the first tab before the second jump, edits the middle file and checks for fresh diagnostics. All three tabs must use the same server. Closing the last tab ends the session. The test restarts the server through a symbolic link, verifies that only existing tabs in the same project join and stops the server from a sibling tab. It switches a tab to plain text, previews Python and checks that only selecting Python reconnects the tab. The original file and server preference must stay unchanged.

To check the environment picker and import resolution, also set `KIRI_TEST_PYTHON_VENV` to an absolute path to a trusted test venv outside the project. Give it a typed package named `kiri-venv-probe`, version `2.3.4`, with a `py.typed` file and a function `from_venv(value: str) -> str` in `kiri_venv_probe/__init__.py`. The default interpreter must lack the package. The test opens the sheet, checks that the folder picker shows hidden environments, cancels the picker and supplies the folder directly. It checks filtering, import resolution and type checking in an unsaved buffer, project isolation, invalid selections, refresh and detachment. A nested file must stay connected after a new `pyproject.toml` appears in its folder and the server restarts. The test keeps settings in memory.

### `-KiriIndentTest`

- Tab, ⇧Tab and ⌥Tab through the event loop: with one caret, a selection over two lines, one whole line, and two carets. Each is one undo.
- The indentation of a file without indented lines, and after a line with a tab is added.
- An indentation that is selected for the tab, an `.editorconfig` that changes while the file is open, and the setting.

### `-KiriMultiCaretTest`

- The Edit menu items (⌃⌘M, ⌃⇧↑, ⌃⇧↓), the count in the status bar and the marked line numbers.
- Carets are added and removed. ⇧↓ adds a caret only in the mode.
- Letters, Return, Tab, ⌫, ⌦, ⌥⌫ and ⌘⌫ at each caret.
- A run of typing is one undo. The carets return with undo and redo. An edit after a save marks the document as edited.
- ⌥← and ⌥→ use the same words as with one caret. A short line keeps the column. Carets that meet become one.
- Selections, case changes, and Copy, Cut and Paste on a separate pasteboard.
- A dead key, composed text and the accent menu.
- ⌃⇧-click, a plain click, Escape, find and Go to Line. A change from another source.
- Shift Right, Shift Left and Toggle Comment.
- The drawing with typing animations on, reduced and off.
- Each side of a split has its own carets. The mode is off in a preview.
- The cost of a key with 1,000 carets.

For a picture, use `-KiriCaretsBelow <n>` with `-KiriForceCaret YES` and `-KiriCaretAt <n>`.

### `-KiriSplitTest`

- Split Editor and Close Split with their key.
- The keyboard moves between the sides with a click, ⌥⌘← and ⌥⌘→, and the tab in the strip. The title and the menus follow. The palette of the other side closes.
- Swap Sides and Move Tab to Other Side. Each editor stays in its slot.
- ⌃⇥ and ⌘1–⌘9 with a tab on the other side. ⌘W shows the neighbour. The other tab closes. The last tab gets the full window.
- Open to the Side from ⌥-click, the context menus, ⌥↩ in the palette, and Split Editor with one tab.
- The preview tab moves to the side with the keyboard. A file that shows already gets the keyboard.
- Tabs and Finder files that are dropped on a side, the drop zone and the middle third.
- A narrow window becomes wider. A tab that moves out ends the split. A restored window is split again.
- Preview to the Side follows typing and can have the keyboard. ⌃⌘P or another tab ends it.
- The group in the Keyboard Shortcuts window.

### `-KiriMarkdownTest`

The Markdown file must have:

- front matter with `tags`, and a nested map that contains `ErikHellman`;
- a Swift code block;
- a picture that is 240 px wide;
- two correct Mermaid diagrams and a broken one;
- links to `https://example.com/kiri` and `notes.md`;
- several screens of text.

The test checks:

- **Switching:** ⌃⌘P, the menu item, and the position in the file in both directions, also after Mermaid draws.
- **The page:** front matter first, Nunito, colored code with a Copy button, GitHub's table, tasks, alert and strikethrough, a picture from the folder, and a transparent background. Dark mode changes the page and the diagrams.
- **Task boxes:** a click and Space tick a box only in the page. A new rendering keeps the tick.
- **Diagrams:** two are drawn, and the broken one shows its error. Each one zooms separately, with a pinch, ⌘-scroll, the buttons and the keyboard. A new rendering keeps the zoom. A double-click and the percentage restore it. A pinch over the text changes the text size.
- **Safety:** no script of the file runs. Links do not change the page. A link to an app, a folder or another app's kind of link asks first, and Cancel opens nothing. Pictures from the internet and from outside the folder wait for Accept. Deny, Always Deny and Always Allow work.
- Another language closes the preview.

| Picture flag | Effect |
|---|---|
| `-KiriMarkdownPreview YES` | Only shows the preview. Add `-KiriMarkdownLine <n>` for a position |
| `-KiriMarkdownZoom <percent>` | Zooms the first diagram and shows its buttons |
| `-KiriMarkdownSnapshot <png>` | Writes the page as WebKit draws it. A window capture of a test launch in the background can miss the page |

### `-KiriTableTest`

The test makes its own CSV files in the temporary folder and opens them in a folder window.

- **Switching:** a CSV file opens as text and makes no table. ⌃⌘P and View ▸ Table Preview show the table, with the keyboard. ⌃⌘P again brings the text back.
- **Content:** the header, rows with too few and too many cells, line numbers after a cell with two lines, and the status bar.
- **Sort:** ascending, descending and the order of the file, with numbers, text and empty cells. Equal rows keep their order. The sort stays after a switch to the text. VoiceOver reads it, and can press a header.
- **Selection:** click, ⇧-click, ⌘-click, arrow keys and Select All. The same rows stay selected after a sort. Copy, Copy Cell, the context menu and the tooltip.
- **Filters:** the filter button, the value list and its counts, ticks, conditions, All and None with a search, the count in the status bar, Clear Filters, and a table without rows. A filter works with a sort, with the selection, with Copy and after a switch to the text.
- **Filter panel:** the keyboard, Escape, a click outside, and what VoiceOver reads. A column with 1,500 values shows 1,000, and the search finds the others.
- **Columns:** a drag on an edge, a double-click on it, and the text size.
- **Separator and header:** both choices, and the file does not change.
- **Back to the text:** Find, Go to Line, Undo and another language.
- **Position:** in both directions, also in a sorted or filtered table. When the filters go, the table returns to its position. The header follows the horizontal scroll.
- **Side by side:** the table follows the typing and stays sorted and filtered. A changed header ends the sort and the filters.
- **Other files:** the preview tab goes to another CSV file and to a Markdown file. A quote that never closes shows the notice. A table with 3,000 columns shows in less than one second.

These flags show the table of the file for a picture or a measurement. They print the times.

| Flag | Effect |
|---|---|
| `-KiriTablePreview YES` | Shows the table |
| `-KiriTableSort <column>` | Sorts by a column. 1 is the first. `<column>:down` sorts descending |
| `-KiriTableFilter <column>:<text>` | Shows the rows with this text in the column |
| `-KiriTablePanel <column>` | Opens the filter panel of the column |
| `-KiriTableLine <n>` | Scrolls to a line of the file |
| `-KiriTableSelect <n>` | Selects the first rows |
| `-KiriTableQuit YES` | Quits after that |

For a measurement, use an optimized build with self-tests.

### `-KiriViewerTest`

- A PNG, an animated GIF, a zip, a tar.gz and an SVG open in their viewers. The status bar shows their details. Nothing saves them.
- Zoom: ⌘+, ⌘0, a pinch and ⌘-scroll around the pointer. A drag moves a zoomed picture. The momentum of a scroll does not zoom. The SVG picture is in the middle of its preview.
- A pinch changes the text size, also from 200%, and does not save it.
- Two pictures, clicked one after the other in the sidebar, both show in the preview tab.
- The GIF plays. A click opens a folder in an archive. Find does not open on a picture.
- A text file with the name `.png` opens as text.
- AVKit and the video player do not load until a video opens.

| Flag | Effect |
|---|---|
| `-KiriViewerVideo <file>` | Adds a video to the test |
| `-KiriZoom <percent>` | Zooms a picture for a screenshot |

### `-KiriHexTest`

- A file that is no text opens in hex, read-only. The arrow keys, copy, find (text and hex), Go to Offset and a change on disk work.
- Typing does nothing before the user accepts the warning. Then it changes bytes, never the length. Undo, redo, paste, revert and save work. A program stays executable after a save.
- A text file with unsaved changes asks before it goes to hex, and comes back at the same place. A picture goes to hex and back.
- The recovery copy of changed bytes opens in hex again.

| Flag | Effect |
|---|---|
| `-KiriHexSelect <from>:<to>` | Selects bytes, for a picture |
| `-KiriHexType <digits>` | Changes bytes, for a picture |

### `-KiriProgramTest`

- Kiri's own library lists its functions with readable names. The filter, the sort, ⌘F and copy work.
- A symbol shows at its place in hex, and the list comes back as it was.
- `/bin/ls` has more than one processor. A damaged program shows a message and opens in hex.

### `-KiriFormatsTest`

The test makes its own files in the temporary folder. The font is one of macOS.

- A MIDI file plays, pauses and seeks. A closed tab stops it. Its notes are almost silent.
- A calendar and a mail open as text and show their previews. The script of the mail does not run, and its picture from the internet does not load.
- A font collection shows its fonts, a sample and the characters. A character says its name.
- A 7z archive and a package from `bsdtar` list their files.
- RTF with a zero byte at its end opens as a preview. The preview follows an edit, and a save keeps the byte.
- A certificate shows its name and its fingerprint. A damaged one shows a message.

### `-KiriDocumentTest`

The test makes its own documents in the temporary folder.

- Kiri makes no Quick Look view at launch, or for a text file. (macOS itself loads QuickLookUI at launch, so the test cannot check the library.)
- A Word document opens read-only and shows its text. The status bar shows its format. Find does not open. ⌘+ and ⌘0 zoom it.
- A file that is dropped on a document goes to Kiri, not to the web view of Quick Look.
- A change on disk shows in the same viewer.
- A document that does not show makes no view. A tab that comes back does not load again. A closed tab releases its view.
- Six fast clicks in the sidebar draw at most two documents, and the last one shows.
- A sheet of 5,000 rows has the notice about missing rows. A short sheet has none.
- A damaged file shows a message. A text file with the name `.docx` opens as text.

| Flag | Effect |
|---|---|
| `-KiriDocumentSamples <folder>` | Opens each file of the folder. Prints the time until it shows, the longest time that the main thread was busy, and the memory of Kiri |
| `-KiriDocumentHold <seconds>` | Keeps each of these files open for a picture. The log has the number of the window |

### `-KiriPDFTest`

The test makes its own PDFs in the temporary folder.

- **Opening:** a PDF opens without text to edit, as wide as the panel. The status bar shows the page and follows the scroll. The last page scrolls clear of the bar. Kiri draws the highlight and the square of the file.
- **Zoom:** ⌘+, ⌘− and ⌘0, a pinch and ⌘-scroll around the pointer. A double-click beside the text fits the width.
- **Text:** select and copy work, but not in a file that does not permit it.
- **Links:** a link in the file, a web link, and a link to a file that asks first. A program, a script and a print command never run.
- **Find:** its options, the position of its marks, ⌘G and ⌘E, and a PDF without text.
- **Go to Page:** the preview of the page, and Escape.
- **Changes on disk:** a file that changes, is empty for a moment, or becomes shorter.
- **Position:** another window, the side and the preview tab open the PDF where it was.
- **Password:** a wrong and a correct one. Kiri does not keep it.
- A damaged file shows a message. A text about PDFs opens as text.
- A PDF with 3,000 pages opens, and find searches it, while the window continues to react.

### `-KiriPDFAnnotateTest`

The test makes its own PDFs in the temporary folder.

- **Marks:** by selection, over lines and pages, and by a drag with a tool on. The corners and the color of a mark. No user name in it. The same text marked again, and a longer mark.
- **Annotations:** a click selects one, also one of another app. Its color, Delete, Escape, and what VoiceOver reads.
- **Undo and Redo** of each change, also after a save.
- **Annotation bar:** the bar and the find bar are never open together. The menu items and their keys. No two commands have the same key. Two rows in a narrow panel. The first mark keeps the preview tab.
- **Saving:** the permissions and the attributes of the file, links, a form, a note, a drawing, the outline and the text stay. The page and the zoom stay.
- **A save that fails:** the original stays the same, byte for byte, and the marks stay open.
- **Limits:** Kiri does not write a signed, an encrypted or a restricted PDF. Annotate a Copy.
- **Recovery copy:** it opens again on the correct file. A very large PDF gets none. Duplicate.
- **Changes on disk:** with and without unsaved marks. Save asks first. Revert, also to an empty file and to a file that is not a PDF.
- **Other places:** another window, Save As, and the close question.
- **Notes:** the card, its place near the edges, long text, color, a move, the note of a mark, save and open again.
- **Text boxes:** by a click and by a drag, the same line breaks while typed and drawn, size, color, width, the arrow keys, the foot of the page, save and open again.
- **Turned and cropped pages:** each kind is where the mouse was, moves in the direction of the key, and stays on the page.
- **Other apps' notes and text boxes:** replies, formatted text, a callout, a border, a stretched look, a locked note, a file that Kiri does not annotate.
- **Looks in the file:** a new color for a note, Undo, Redo and a second Undo, in a recovery copy and in the saved file. Kiri's own note and one of another app, also on a turned page.
- **Saving while text is typed:** ⌘S, the recovery copy, Undo after the save, and the close question.
- **Around a card:** scroll and zoom, find, VoiceOver, a narrow panel at the side, and another window.
- **Pen:** a line, a dot, the widths and the colors, one undo step for each line, no user name. The line looks the same after the mouse button is released. Select near the line, move, color, width, Delete, save and open again.
- **Pen on turned and cropped pages:** the line is where the mouse was, and is cut at the edge.
- **Other apps' drawings:** several lines, pressure, dashes, two colors, a transparent and a stretched one. The look stays after a move and a save.
- **Saving while a line is drawn:** ⌘S, the recovery copy, and a file that changes at that time.
- **Around the pen:** scroll and zoom, find, the page keys, VoiceOver, a narrow panel.
- **Speed of the pen:** lines of 2,000 and 10,000 points on a large page, and a page with 500 lines. It prints the time for each event and each frame.

| Flag | Effect |
|---|---|
| `-KiriPDFStage <name>` | Runs one part: `mark`, `bar`, `kept`, `failed`, `limit`, `recovery`, `disk`, `places`, `notes`, `boxes`, `turned`, `others`, `looks`, `typing`, `around`, `pen`, `lines`, `penturned`, `ink`, `pensave`, `penaround` or `penspeed` |
| `-KiriPDFKeep <folder>` | Copies the saved PDFs there, to check them with another program |

These flags prepare a screenshot of a PDF:

| Flag | Effect |
|---|---|
| `-KiriPDFMark "highlight yellow word; underline blue other"` | Marks words on the current page |
| `-KiriPDFBar YES` | Opens the annotation bar |
| `-KiriPDFTool <kind>` | Turns a tool on |
| `-KiriPDFWrite "note blue 380 560 words; text pink 60 300 words"` | Puts notes and text boxes on the current page, in points from its bottom left corner. The last one stays open |
| `-KiriPDFDraw "blue medium 60,300 80,320 100,300; pink thick 60,200"` | Draws lines on the current page, in points from its bottom left corner. One point is a dot |
| `-KiriPDFWritten YES` | Closes the last one too |
| `-KiriPDFSelect <n>` | Selects an annotation of the page. The first one is 0 |
| `-KiriPDFSaveTo <path>` | Saves as another file and prints the time |

### `-KiriLargeFileTest`

- A file above the limit opens read-only after the question, and not at all after Cancel. A file below the limit opens in the editor.
- The viewer counts the lines. Nothing saves the file.
- Find counts the matches and goes to them. Go to Line works.
- The viewer follows a file that grows, and starts again when the file becomes shorter.

| Flag | Effect |
|---|---|
| `-KiriLargeFileAnswer YES\|NO` | Answers the question "Open it read-only?" |
| `-KiriFind <word>` | Opens find. Add `-KiriFindCase`, `-KiriFindRegex` or `-KiriFindNext <n>` |
| `-KiriGoToLine <n>` | Goes to a line |

### `-KiriRemoteTest`

This test needs an SSH server. A script starts one, runs the test and stops the server:

```sh
scripts/test-remote.sh <path of Kiri.app>          # all stages
scripts/test-remote.sh <path of Kiri.app> folder   # one stage
```

`scripts/test-sshd.sh` runs `/usr/sbin/sshd` as your user, on 127.0.0.1 and a high port, with its own keys and configuration in a temporary folder. It does not read or change `~/.ssh`, and it does not need Remote Login. This server cannot check a password. Thus a script that replaces ssh asks for passwords and codes, and a script that replaces sudo has its own password. The test uses its own Keychain service and deletes it.

| Stage | Check |
|---|---|
| `open` | A file opens with its host in the tab. Encoding, a new file, a folder, a missing host, pictures and other files that Kiri refuses |
| `save` | The bytes, the permissions and the links after a save. Text that you type during a save, a second ⌘S during a save, and a second save that fails |
| `conflict` | A file that changed on the host: overwrite, reload and cancel |
| `lost` | The connection breaks before and during a save. Try again |
| `recovery` | The recovery copy, and the document that opens from it |
| `close` | The close question for a tab |
| `restore` | A restored tab does not connect until it is selected |
| `signin` | A passphrase, a wrong one, Cancel, Remember, a jump host with the same key, a new host and a changed host key |
| `panel` | Open Remote: hosts, folders, typing a path, recent places |
| `cli` | Requests of `kiri host:/path` |
| `folder` | The sidebar: reading, create, rename, find, the palette, a lost connection. The state of a folder on the screen: "Reading…", the reason of a failure, and its rows |
| `folder-restore` | A restored folder window does not connect by itself. Then its subfolders open again: at most 8 reads at a time, a refused and a deleted subfolder, a lost connection, Cancel, and the setting Reopen subfolders off |
| `sudo` | Open and save with sudo, a wrong password, Cancel |
| `log` | The last 10 MB, new lines, rotation, Load Whole File, Follow File, a lost connection, the private copy |
| `password` | Passwords and one-time codes. It needs a launch of its own |
| `quit` | Quit with unsaved text on a host. It needs a launch of its own |

| Flag | Effect |
|---|---|
| `-KiriRemoteFolder <folder>` | The folder of `scripts/test-sshd.sh`. Kiri then uses only the configuration in it |
| `-KiriRemoteStage <stage>` | Runs one stage |
| `-KiriRemoteSSH <program>` | Starts this program in place of ssh |
| `-KiriRemoteShow <state>` | Shows one state for a picture and prints the number of its window: `hosts`, `panel`, `signin`, `hostkey`, `folder`, `sudo`, `refused`, `idle` or `log` |

### `-KiriFeedbackTest`

- Help ▸ Discuss Kiri on GitHub opens the page of the discussion. The test reads the address and does not start the browser.
- Help ▸ Send Feedback… opens the window. The screenshot of the document window is not empty, and it is off until you turn it on.
- ⌘Return sends only when there is text. A click makes the screenshot larger. Escape and Cancel close the window.
- With an email address, the form does not say that the feedback is anonymous. An address with a mistake is not sent.
- A test launch never sends anything.

For a picture, use `-KiriShowFeedback general|crash|missing` with `-KiriFeedbackText <text>`, `-KiriFeedbackEmail <address>`, `-KiriFeedbackScreenshotOn YES`, `-KiriFeedbackPreview YES`, `-KiriFeedbackThanks YES` or `-KiriFeedbackShot <path>`.

### `-KiriFeedbackAskTest`

The test gives Kiri two days of use, and then opens files. It waits less than 20 s.

- The question shows a moment after a file opens on the third day. The keyboard stays in the text.
- Escape closes the question, also over a picture. The first typed character closes it. A different tab takes it along.
- It does not show over unsaved changes, find, the palette or a `kiri -w` document. The next file that opens tries again.
- It never shows two times, and never after feedback was sent.
- Answer… opens the feedback window with the question as its title.
- The test writes none of the three preferences.

For a picture, use `-KiriShowFeedbackAsk YES`.

### `-KiriWhatsNewTest`

Give it a notes file, for example `docs/release-notes/1.0.0.md`, and no document. With a document there is no first-run hint, and without the notes there is nothing to show. Checks then fail.

```sh
Kiri.app/Contents/MacOS/Kiri -KiriShowWhatsNew <notes file> -KiriWhatsNewTest YES -ApplePersistenceIgnoreState YES
```

- The first tab shows the notice in place of the first-run hint, with Close and the "Don't show after updates" box. Other tabs do not show it.
- Escape closes it. Help ▸ What's New in Kiri shows it again. The first typed character ends it.
- A document from `kiri -w`.

### `-KiriSidebarRowsTest`

The test makes its own folders in the temporary folder: one with 5,000 files, and one with 100 subfolders of 20 files. It is not part of `-KiriBehaviorTest`.

- **The checks count rows.** `SidebarProbe` counts the rows that SwiftUI makes or draws again. An open folder makes only the rows near the visible area. ↓ draws two rows. Find, Home and End make only the rows near their path.
- All 5,000 files have a git mark. When the marks go and come back, only the rows near the visible area are drawn.
- The list scrolls to the match of find, also in a closed folder, and each time to the first and the last row.
- **The times are information.** The lines with `SELFTEST INFO` show the longest block of the main thread, and separately the time to read and sort the folder. They do not fail the test. Use a Release build with `KIRI_SELFTEST` for them.
- SwiftUI draws only a visible window. Thus the test puts its windows above all others. They are almost transparent and ignore the pointer. If the screen is locked, the test skips its checks.

### `-KiriPerfTest`

It measures the cost of typing, scrolling and the find bar on the open file.

### `-KiriRelaunchTest`

These tests need two launches, one for each phase.

| Phases | Check |
|---|---|
| `crash`, then `recover` | Unsaved documents return after `kill -9` |
| `pdf-crash` (with a PDF that contains "apple"), then `pdf-recover` | Unsaved marks and drawings on a PDF, and the text of an open note, return after `kill -9` |
| `frame-set`, then `frame-check` | The window keeps its frame |
| `restore-quit`, then `restore-check` ¹ | A window that was open returns one time |
| `tabs-quit` (three files), then `tabs-check` | The window returns with its three tabs in order, and the same tab in front |
| `split-quit` (three files), then `split-check` ¹ | A split window returns with the same sides, keyboard and edge |
| `position-quit` (three files of 400 lines or more), then `position-check` ¹ | The tabs return at their scroll positions, also a tab that did not show |
| `folder-quit`, then `folder-check` ¹ | A folder window returns with its open subfolders. The test uses its own folder in the temporary folder |
| `empty-check` | With nothing to restore, Kiri starts with one empty document |

¹ Both launches need `-NSQuitAlwaysKeepsWindows YES`.

These tests need the restoration of AppKit, so run them **without** `-ApplePersistenceIgnoreState YES`. For this reason they run only in a copy of the app with a different bundle identifier and name. The saved state of that copy is separate from your Kiri.

### More flags

The code has more flags for pictures and for debugging, such as `-KiriPalette <text>`, `-KiriWindowSize <width>x<height>` and `-KiriStatusShow <item>:hover`. A comment in the code describes each one. To list them:

```sh
grep -rn 'forKey: "Kiri' App/Kiri
```

## Launch time

`-KiriLaunchTiming YES` prints the time to the first window. Compare a Release build of `main` with a Release build of your branch, over many runs. See the launch rule in [App/AGENTS.md](../App/AGENTS.md#launch-time).

## Fake logs

Two scripts make logs to test the viewer for large files. They need Python 3.9 or later and no packages.

```sh
scripts/fake-log.py | kiri -                 # a live stream; --cpu and --rate set the speed
scripts/fake-log.py -o /tmp/app.log          # append to a file, to follow it
scripts/fake-logfile.py /tmp/huge.log -s 10G # one large file; --span sets the time range
```

Both have `-f logcat|server|nginx|json|syslog` and `--help`.
