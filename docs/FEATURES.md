# Features

This file describes how each feature of Kiri behaves. The [README](../README.md) has the short list and the keyboard shortcuts. [DESIGN.md](DESIGN.md) describes how the features look. [ARCHITECTURE.md](../ARCHITECTURE.md) describes how they work in the code.

The keys in this file are the default keys. You can change them in Settings ▸ Shortcuts.

- [Launch](#launch)
- [Files, encodings and saving](#files-encodings-and-saving)
- [Tabs and windows](#tabs-and-windows)
- [Side by side](#side-by-side)
- [Folder sidebar](#folder-sidebar)
- [Files on a host (SSH)](#files-on-a-host-ssh)
- [Editing](#editing)
- [Syntax highlighting](#syntax-highlighting)
- [Python language servers](#python-language-servers)
- [Find and replace](#find-and-replace)
- [Command palette, language picker and Go to Line](#command-palette-language-picker-and-go-to-line)
- [Git blame](#git-blame)
- [Git changes](#git-changes)
- [Git branch](#git-branch)
- [Markdown preview](#markdown-preview)
- [CSV files as a table](#csv-files-as-a-table)
- [Calendars, mails and RTF](#calendars-mails-and-rtf)
- [Hex view](#hex-view)
- [Programs and libraries](#programs-and-libraries)
- [Large files and live logs](#large-files-and-live-logs)
- [Pictures, videos, sounds and archives](#pictures-videos-sounds-and-archives)
- [Fonts and certificates](#fonts-and-certificates)
- [Office and iWork documents](#office-and-iwork-documents)
- [PDFs](#pdfs)
- [Zoom](#zoom)
- [Status bar](#status-bar)
- [Themes and animations](#themes-and-animations)
- [Settings](#settings)
- [Updates, feedback and privacy](#updates-feedback-and-privacy)

## Launch

- Kiri shows its first window after about half a second on a MacBook Pro with M1 Max. `-KiriLaunchTiming YES` measures this.
- If macOS keeps windows when you quit, a window comes back with all its tabs. The macOS setting is System Settings ▸ Desktop & Dock ▸ "Close windows when quitting an application" (off).
- If macOS does not keep windows, Kiri opens the last folder or file that it showed. This occurs only when you start Kiri without a file: from the Dock, from Finder, or with `kiri` alone. For a folder, the file that was in front opens too. If the file or folder is gone, Kiri shows an empty editor. To turn this off, use Settings ▸ Editor ▸ Reopen at launch.
- A folder comes back with its open subfolders. See [Folder sidebar](#folder-sidebar).
- An empty untitled document shows a hint with these lines: Open a file, Open a folder, Everything else (the command palette), and Install the kiri command (until it is installed). Below them are the five most recent files and folders. Each line is a button. The hint goes away when you type.

## Files, encodings and saving

- Kiri opens all text files: plain text, Markdown, JSON, YAML, TOML, XML, CSV, logs and source code.
- It detects the encoding: UTF-8, UTF-16 or UTF-32 (with or without BOM), or Windows Latin 1. It detects the line endings: LF, CRLF or CR. A save keeps both. You can change them in the status bar or in the Format menu.
- **Only a save changes the file.** Use ⌘S, the Save button, or File ▸ Save As….
- The Save button is a small glass circle when there is nothing to save. It becomes an amber Save pill when the document has unsaved changes. The tab then shows a dot.
- When you close a tab or quit, Kiri asks about unsaved changes.
- Five seconds after an edit, Kiri writes a recovery copy to `~/Library/Autosave Information`. It never writes one beside your file. After a crash, the next launch opens the document with its unsaved changes. A save, a revert or a close deletes the copy.
- File ▸ Revert to Saved goes back to the content of the file.
- If another program changes the file (for example git or a formatter), Kiri loads the new content when the document has no unsaved changes. If it has unsaved changes, Save asks before it overwrites the file.
- File ▸ Open Recent has the last five files and folders. A folder opens in a folder window.
- When you open a file again, also after a restart, Kiri shows the same selection and the same top line. Kiri keeps this for the 500 files that you used last. It stores a hash of each path, not the path.
- **Drag and drop:** files that you drop on a Kiri window open as tabs of that window, in the same order. A folder opens in its own window. Kiri does not have to be the active app. Text that you drop goes into the document.

## Tabs and windows

- Documents open as tabs in one window. The tabs are Kiri's own, not the window tabs of macOS. Thus a file that opens never makes a window, and window managers (AeroSpace, yabai, Rectangle) have nothing to move.
- The empty part of the top bar works as a title bar. Drag it to move the window. Double-click it to zoom the window, or to do what you selected in System Settings ▸ Desktop & Dock: Fill, Zoom, Minimize or Do Nothing.
- Each tab keeps its own selection, scroll position and find bar.
- Drag a tab out of the strip to give it its own window. Drag it onto the strip of another window to move it there. Window ▸ Move Tab to New Window and Window ▸ Merge All Windows do the same.
- The selected tab shows its full name. The other names become shorter in the middle ("Greet….swift"). If the tabs do not fit, the strip scrolls, and a menu at its end lists all tabs.
- The tooltip of a tab is the path of its file. Files with the same name also show their folder ("index.ts · api").

## Side by side

A window can show two tabs next to each other, under one tab strip.

- View ▸ Split Editor (⌘\\) shows the tab that you used before beside this one. ⌘\\ again closes the split. If the window has only one tab, Go to File opens, and you select a file.
- **Open to the Side** shows a file or a tab on the other side. You can use:
  - ⌥-click on a file in the sidebar or on a tab;
  - ⌥↩ in the sidebar or in the palette;
  - the first item in the context menu of a sidebar file or a tab;
  - a drag of a tab, or of a file from Finder, onto the left or right side of the editors. A file that you drop in the middle opens as a normal tab.
- The side with the keyboard has a thin accent edge. The top bar, the window title and the menus apply to that side. To move to the other side, click it, click its tab, or press ⌥⌘← or ⌥⌘→.
- ⌘W, ⌘1–⌘9 and ⌃⇥ act on the side with the keyboard. ⌃⇥ does not stop at the tab on the other side.
- Drag the gap between the sides to change their widths. Double-click it to make them equal.
- View ▸ Swap Sides and Window ▸ Move Tab to Other Side change the order.
- View ▸ Preview to the Side (⌥⌃⌘P) shows the text of a Markdown, SVG, CSV, calendar, mail or RTF file with its preview beside it. The preview follows your typing.
- If the window is too narrow, it becomes wider. A split window is split again at the next launch.

## Folder sidebar

Open a folder with `kiri <folder>` or File ▸ Open Folder…. Its files show in a sidebar beside the editor.

**Preview tab**

- A click on a file, or Space, shows the file in the preview tab. The title of this tab is slanted. The next file that you click replaces it, so you can look through a folder with only one tab. These files do not go into Open Recent.
- To keep the tab, edit or save the file, double-click its row or its tab, or press Return on its row.
- A click on a file that is already open selects its tab.

**Rows**

- Each file has an icon for its type, in the color of its language. Folders are amber.
- The name of an open file is bold. The name of the file in the preview tab is also slanted. A file with unsaved changes has an amber dot.
- In a git repository, a file that differs from the last commit has a color and a letter. See [Git changes](#git-changes).
- The context menu has Open in New Window, Reveal in Finder, Copy Path and Copy Relative Path. A file also has Open to the Side and Rename…. A folder and the empty area have New File….
- You type a new name in the row itself. Return accepts the name and Escape cancels. Kiri refuses a name that exists. The tab of a renamed file changes with it.

**Keyboard**

- If you open a folder together with a file, the keyboard is in the editor. If you open only a folder, the keyboard is in the sidebar.
- ⌘F in the sidebar finds a file or folder by its name, anywhere in the folder. It also looks in closed folders and opens them for a match.
- ⌘G and ⇧⌘G (or ↓ and ↑) go to the next and the previous match. Return keeps the keyboard on the match. Escape goes back to the row where you started.
- The sidebar has its own search text. It is not the text of the editor's find bar.

**Open subfolders**

- When you open a folder again, the subfolders that were open in its sidebar open too. This applies after a relaunch, and with Open Recent, Open Folder…, Open Remote… and `kiri <folder>`.
- The top of the folder shows first. The subfolders open immediately after it.
- If a subfolder is in a closed folder, it opens when you open that folder.
- Kiri ignores a subfolder that was deleted or renamed.
- If a folder is open in two windows, each window has its own open subfolders. Kiri remembers the last change in either window.
- Kiri remembers up to 100 open subfolders for each folder, for the 50 folders that you used last.
- To turn this off, use Settings ▸ Editor ▸ Reopen subfolders. Folders then open with only their top level, and Kiri deletes the list of open subfolders.

**Changes and width**

- The sidebar shows files that Finder, git, a build or another editor creates, renames or deletes.
- Drag the edge to change the width (180 to 400 pt). Double-click the edge for the default width (230 pt). Kiri remembers the width. In a narrow window the sidebar becomes narrower, so that the editor keeps its space.

## Files on a host (SSH)

Kiri opens files and folders on another computer that you can reach with `ssh`. The host needs only OpenSSH with SFTP, as Linux and macOS have it. Kiri installs nothing there.

**Opening**

- File ▸ Open Remote… (⌥⌘O) opens a panel. It lists the places that you used last and the hosts in `~/.ssh/config`. Select a host to look through its folders, or type `host:/path`. A file opens as a tab, and a folder opens in its own window with a sidebar.
- In a terminal on your Mac: `kiri myhost:/etc/hosts`, `kiri me@myhost:~/site`, or `kiri myhost:/var/log/syslog:120` for a line.
- The tab shows the name of the host. Tabs of this Mac and of hosts can share a window.
- A path that does not exist opens as an empty file. The first save creates it.
- Only text files open from a host. For other files, such as pictures, PDFs, archives and programs, Kiri shows a message. The hex view is not available.
- Git blame, git changes and the git branch are not available for files on a host.

**Signing in**

- Kiri uses the `ssh` of macOS, with your configuration, your keys and your agent.
- If the host needs a password, the passphrase of a key or a one-time code, Kiri asks in a sheet. **Remember in my Keychain** keeps a password or a passphrase. Without it, Kiri forgets them when it quits. Kiri never keeps a one-time code. It also does not keep the answer to the last try that ssh permits (usually the third), because another key can give access after it.
- Kiri shows the fingerprint of a host that is new to your Mac, and connects only if you accept it. If the key of a known host changed, Kiri does not connect.

**Saving**

- ⌘S sends the text to the host. The file keeps its owner, its permissions and its links. A connection that breaks during a save does not damage the file.
- Text that you type while Kiri sends a save is not part of that save. It stays unsaved until you press ⌘S again.
- If the file changed on the host since you opened it, Kiri asks before it overwrites the file. When you return to Kiri, it loads a changed file again if you have no unsaved changes.
- If the connection is lost, your text stays. Save again when the host is available.
- Unsaved text survives a crash, as for a file on your Mac.

**sudo**

- If the host does not let you read or write a file, Kiri offers **Open with sudo** or **Save with sudo**. This applies to that file only. The tab then also shows "sudo".
- Kiri asks for your sudo password if the host needs it. It writes no recovery copy of a file that you opened with sudo.

**Folders**

- The sidebar works as for a folder on your Mac: the preview tab, find, New File… and Rename…. Reveal in Finder is not available.
- ⌘K finds the files of the folder by name.
- After a restart, a folder window comes back without a connection. When you select Connect, the folder shows, and then the subfolders that were open open again.
- If the host refuses to show a subfolder, that subfolder stays closed. Open it to see the reason. If the connection is lost or you cancel the sign-in, the subfolders open after the next successful connection.
- Kiri does not see changes on the host immediately. It reads the open folders again when you return to Kiri, or with the button at the top of the sidebar. If you use the button and the host is not available, a message tells you why, and the rows stay.

**Logs**

- A file of 50 MB or more opens read-only and shows its last 10 MB. Kiri follows new lines, also after the log rotates. The line numbers count from the start of the part that shows.
- **Load Whole File** in the status bar copies the complete file to your Mac, with its progress and Cancel. Kiri then continues to follow it.
- View ▸ Follow File does the same for a smaller file. Select it again to edit the file.
- If the connection is lost, the text stays, and the status bar has Try Again.
- The copy on your Mac is private. Kiri deletes it when you close the tab.

**After a restart**

- The tabs and folders of a host come back, but Kiri does not connect and asks no password. Select a tab or press Connect to load it. A file that was open with sudo opens without it.

## Editing

- The editor has line numbers, a current-line highlight and optional line wrapping.
- Tab types one level of indentation: a tab, or the spaces to the next level. If the selection holds a whole line or more than one line, Tab indents these lines.
- ⇧Tab removes one level from each selected line: one tab, or up to that number of spaces.
- Shift Right (⌘]) and Shift Left (⌘[) do the same for each selected line, wherever the caret is.
- ⌥Tab always types a tab character.
- Toggle Comment (⌘/) uses the comment style of the language. It is off for formats without comments, such as plain text, JSON and CSV.

**Indentation**

Kiri uses the first of these that gives an answer:

1. The indentation that you select in the status bar. It applies to this tab until you close it.
2. `.editorconfig` files: `indent_style`, `indent_size` and `tab_width`. Kiri reads the file in the folder of the document and in the folders above it, up to a file with `root = true`. It does not do this for files on a host.
3. The first indented lines of the text. If at least half of them start with a tab, the file uses tabs. If not, Kiri uses the most common step from one line to a deeper line.
4. The usual style of the language, for example 4 spaces for Swift and Python, 2 spaces for JSON, YAML and JavaScript, and tabs for Go and Makefiles.
5. Settings ▸ Editor ▸ Indentation.

A level has at most 8 spaces. A new selection does not change the text that is there.

**Multi-line editing**

- ⌃⇧↑ and ⌃⇧↓ (Edit ▸ Add Caret Above, Add Caret Below) add a caret in the same column on the line above or below. The opposite key removes the last caret.
- ⌃⇧-click adds a caret at any position, or removes it.
- These actions then apply at every caret: type, delete, move, select, copy, paste, Tab, ⇧Tab, Shift Left, Shift Right, Toggle Comment and the case changes. One undo removes a run of typing at all carets.
- If the text on the clipboard has as many lines as there are carets, each caret gets one line.
- ⌃⌘M (Edit ▸ Multi-Line Editing) turns the mode on. In this mode ⇧↑ and ⇧↓ also add carets.
- To go back to one caret, press Esc or ⌃⌘M, or click "Multi-line · 4 lines" in the status bar.

## Syntax highlighting

- Tree-sitter colors Swift, JSON, YAML, Markdown, JavaScript, TypeScript, TSX, Python, shell, HTML, CSS, Go, Rust, Java, Kotlin, C#, C, C++ and Zig.
- A small built-in lexer colors other formats, for example TOML, INI, XML, CSV, SQL, Ruby, Objective-C, Makefile, Dockerfile, patches and diffs, PowerShell, batch files, calendars and mails. It also colors files larger than 10 MB.
- Kiri colors only the visible text, so large files stay fast.

## Python language servers

Install a Python language server separately. Choose a server you trust. It runs with your permissions and can read project files. Kiri sends it the project folder and the paths and unsaved text of open Python files in that project.

- **ty**. Run `uv tool install ty@latest`. Open a local Python file and select **LSP ▸ Start ty** in the status bar. Kiri looks in `~/.local/bin`, `/opt/homebrew/bin` and `/usr/local/bin`, in that order. For another installation, use **Choose Server…** and select the `ty` executable. Kiri runs `ty server` directly.
- **Pyright and Basedpyright**. Use **LSP ▸ Choose Server…**. Press ⇧⌘G to enter the full path of `pyright-langserver` or `basedpyright-langserver`. Click **Start**. Kiri supplies `--stdio`.
- **Other servers**. Choose an executable that uses standard input and output without arguments, such as `pylsp`. Kiri uses UTF-16 positions and diagnostics that the server sends automatically.

Start the server once per project. Kiri uses the folder open in the sidebar if it contains the file. Otherwise Kiri looks up the directory tree for an active project, a saved environment, `pyproject.toml`, `ty.toml`, `pyrightconfig.json` or `.git`. If it finds none, it uses the file’s folder. Python files already open in that project and those you open later share the server. Selecting Python as a file’s language also connects it to the running server. Previewing a language leaves the connection unchanged.

**Choose a virtual environment**

1. Open a local Python file and select **LSP ▸ Environment & Packages…**. Check the project path at the top.
2. Select **Attach venv…** and choose the folder that contains `pyvenv.cfg`, such as `.venv`. The picker shows hidden folders. Only choose an environment you trust. The language server can run its Python interpreter.
3. Filter the list by package name to see installed versions. Select **Refresh packages** after installing or removing a package. You can use the list with the server stopped.

Kiri remembers the folder for this project. **Change venv…** switches environments. **Detach** restores the server’s default import settings and leaves the folder on disk. A running server restarts with the same project and open buffers, including unsaved edits. Kiri checks the saved environment before each start. If the check fails, change or detach the environment and start the server again. If the server is stopped, start it when you want diagnostics.

Kiri lists packages that have distribution metadata in the environment’s own `lib/python*/site-packages`. Packages inherited from the system or added only to the import path can be available to Python without appearing here.

Kiri underlines errors with a solid line and other diagnostics with a dashed line. Hold the pointer over the underlined text for 140 ms to see the severity and message in larger type. Move off the text or press Escape to dismiss the tooltip. If diagnostics overlap, the tooltip lists each distinct message at the pointer. Open **LSP** for the list of diagnostics in the file. Select one to go to its line and column. The count includes all diagnostics. The menu shows the first 100.

**Control-click a name** to go to its definition. If the server does not offer definitions, Control-click opens the context menu. Kiri opens the first local definition the server returns. In the same project, you can Control-click another name in the new tab straight away. A right-click still opens the context menu. Control-Shift-click still adds or removes a caret.

To complete a name, type its first letters and select **LSP ▸ Complete Word**. This option requires a server that offers completions. Kiri lists each plain name once. It skips suggestions that require snippets, automatic imports or other edits.

**LSP ▸ Stop Project Server** disconnects all files in the project. Closing one tab leaves the other tabs connected. Kiri stops the server when the last Python file disconnects and remembers the executable. If you see **LSP !**, open the menu for the error and choose a server again.

Python LSP works on saved local files up to 1,048,576 UTF-16 units. Syntax highlighting works independently.

## Find and replace

- The find bar (⌘F, or ⌥⌘F with replace) floats over the top of the editor. The text does not move down.
- Matches highlight while you type, with a count ("3 of 12").
- Options: match case, and regular expressions (ICU syntax, `$1` in the replacement).
- Replace and Replace All are one undo step each.
- The search text is the shared find text of macOS. If you press ⌘E in another app, Kiri uses that text.
- Kiri searches long files in the background.

## Command palette, language picker and Go to Line

**Command palette** (⌘K or ⌘P)

- One field finds a file in the folder of the window, another tab, a recent file or folder, or a command. Type some of its letters: "grsw" finds Greeter.swift and "tc" finds Toggle Comment. The matching letters are marked.
- The palette reads its commands from the menu bar. Each command shows its menu and its key.
- Without text, it lists the other tabs, then the recent files, then the commands.
- ↑ and ↓ select a row. Return opens the file or runs the command. Esc or ⌘K closes the palette.
- `>` shows only commands. `:` goes to a line.
- When you select a theme, light or dark, or a language, the window shows it immediately. Return keeps it. Esc or another row restores the previous one.
- Kiri reads the files of the folder in the background, up to 20,000 files. It ignores `.git`, `node_modules`, build folders and similar folders.

**Language picker** (⌃⌘L, or the language in the status bar)

- It shows only the languages. You can search by name, file extension or file name: "rs" finds Rust, "yml" finds YAML and "Gemfile" finds Ruby.
- ↑ and ↓ show the language in the document. Return keeps it. Esc restores the previous one.

**Go to Line** (⌘L)

- This is the palette with a colon in the field. `:42` shows line 42 while you type. `:42:7` also sets the column. Return keeps the position. Esc goes back.
- In a PDF it is **Go to Page**: `:5` shows page 5.

## Git blame

Use the button in the top bar, View ▸ Git Blame, or ⌃⌘B. The file must be in a git repository.

- A column left of the line numbers shows who last changed each line: name and email. It applies to the current tab only.
- Rest the pointer on a name to see a card with the date, the hash and the full message of the commit. ⌥⌃⌘B (View ▸ Show Blame for Line) shows the card for the line of the caret. Escape closes it.
- Lines that you change show as not committed yet. Kiri runs git again when you stop typing and when you return to Kiri.
- Kiri runs git for blame only while the column shows. It uses an installed git: from Homebrew, or from Apple's developer tools.

## Git changes

View ▸ Git Changes is on by default. It marks the lines that differ from the last commit, to the right of the line numbers:

| Mark | Meaning |
|---|---|
| Green bar | Added lines |
| Amber bar with round ends | Changed lines |
| Red wedge between two lines | Deleted lines |

- The marks follow your typing, before you save.
- Click a mark, or press ⌥⌃⌘C (View ▸ Show Change), to see the committed lines below the change. **Revert** puts them back as one edit that you can undo.
- ⌃⌥↓ and ⌃⌥↑ go to the next and the previous change. View ▸ Revert Change reverts the change at the caret.
- Kiri reads the committed file when the file opens and when you return to Kiri. A file that git does not track has no marks.

**In the sidebar**

If the folder of the window is in a git repository, the sidebar shows which files differ from the last commit:

| Name and letter | Meaning |
|---|---|
| Amber, `M` | Changed |
| Green, `A` | Added: a new file that is part of the next commit |
| Green, `U` | Untracked: a new file that git does not know |
| Red, `!` | A conflict from a merge |

- The color for changed files is the accent color of the theme. Thus it is amber only in Honey.
- A folder has a small ring and the color of what is in it. If it contains different kinds, a conflict comes first, then a change, then a new file. A deleted file counts as a change of its folder.
- The marks follow a save, `git add`, a commit and a checkout, usually in less than two seconds. If the repository of the folder is above the folder of the window, some of them show when you return to Kiri.
- Ignored files have no mark. The files in a submodule have no marks, and neither do the files of a repository inside a folder that is not in a repository.
- View ▸ Git Changes turns these marks off together with the marks in the text.

## Git branch

The top bar shows the git branch of the file, for a file in a git repository.

- **A dot after the name** means that the repository has uncommitted changes: changed, staged or new files. Files that git ignores do not count. Text that you did not save does not count.
- The branch and the dot follow a commit, a checkout or a change in another program after a moment. In build and package folders, such as `node_modules`, Kiri sees a change when you return to Kiri.
- Without a branch, for example during a rebase, the top bar shows "Detached" and the commit.
- A long name loses its middle. The tooltip has the full name. A narrow window shows only the symbol and the dot.
- In a folder window without a file, it is the branch of the folder.
- A submodule counts as changed only if another commit of it is checked out.

## Markdown preview

Use the Text / Preview switch in the top bar, View ▸ Markdown Preview, or ⌃⌘P.

- The preview uses the colors of the theme and the Nunito font.
- It supports GitHub's tables, task lists, strikethrough and alerts (`> [!NOTE]`). You can tick the boxes of a task list in the preview. This does not change the file.
- Code blocks have the same colors as in the editor, and a Copy button.
- Front matter shows as a table at the top: YAML between `---` lines, or TOML between `+++` lines.
- ```` ```mermaid ```` blocks become diagrams in the colors of the theme. Mermaid is part of the app. It loads only when a file has a diagram.
- When you switch, Kiri keeps your position in the file.

**Links, pictures and safety**

- Links open in the browser. A link to a text file opens in Kiri. Kiri asks before a link opens another app, a file in another app, or a program.
- Pictures from the folder of the file load immediately.
- Pictures and media from the internet, or from outside the folder, do not load until you accept them in a notice at the top. The reason is that a server can see that you opened the file. Settings ▸ Privacy has the options Ask, Always Deny and Always Allow.
- The scripts in the file never run.

**SVG files** open as a picture, with the same switch to edit the XML text.

## CSV files as a table

A CSV or TSV file opens as text. Use the Text / Table switch in the top bar, View ▸ Table Preview, or ⌃⌘P to see it as a table. The table is read-only. It never changes the file.

- The first row is the header and stays at the top.
- The column on the left shows the line of each row in the file, also after a sort.
- Kiri finds the separator: comma, semicolon, tab or `|`. The status bar shows it, and the number of rows. Its menu changes the separator, and has First Row Is Header. These choices stay while the tab is open.
- **Sort:** click a header to sort ascending, click again to sort descending, and click again for the order of the file. Numbers come before text in the ascending order. Empty cells are always last. Rows with equal cells keep their order.
- **Filter:** click the filter button at the right end of a header. The panel has these parts:
  - Sort A to Z and Sort Z to A.
  - One condition. For text: contains, does not contain, is, starts with, ends with. For numbers: =, ≠, <, ≤, >, ≥ and between. For both: is empty and is not empty. Text conditions ignore case and accents. Numbers use the decimal sign of the column.
  - A list of the values of the column, with a checkbox and the number of rows for each. The search field finds values. **All** and **None** change the values that the search shows. The list shows the first 1,000 values, and the search reaches all of them.
  - **Clear Filter**, for this column.
- Each change applies immediately. A row shows if it passes the filters of all columns. The value list of a column has the values of the rows that pass the filters of the other columns.
- While a filter is on, its button is filled. The status bar shows "499 of 1,204 rows" and **Clear Filters**.
- **Keyboard:** ⌥↓ goes from the rows to the filter buttons. ← and → select a button, and Space opens the panel. ↓ in the search field goes to the list, and Space changes a checkbox. Escape closes the panel.
- **Numbers** can have thousands separators, and a decimal point or a decimal comma. A column with only numbers aligns right. A cell always shows the exact text of the file.
- Each row has one line. A cell with line breaks shows its first line and "…". The tooltip has the full text.
- Drag the edge of a header to change the width of a column. Double-click the edge to fit the cells.
- Select rows with a click, ⇧-click, ⌘-click, a drag, or the arrow keys. ⌘C copies them with tabs between the cells, for a spreadsheet. Rows that a filter hides are not selected and not copied. A right-click has Copy Row and Copy Cell.
- When you switch, Kiri keeps your position in the file. The sort and the filters stay until you close the tab, or change the header row or the separator. Kiri does not store them.
- Find, Go to Line and commands that edit go to the text.
- Rows with too few or too many cells show too. If a quote never closes, Kiri shows it as plain text, and a notice names its line.
- A file of 50 MB or more opens in the viewer for large files, which has no table.

## Calendars, mails and RTF

These files are text. The Text / Preview switch, the View menu and ⌃⌘P show them as a person reads them. The preview is read-only.

- **Calendars** (`.ics`) open as text. The preview shows each event with its day, time, place, people, reminders and description. It shows the times in the time zone of your Mac, and says in words how an event repeats. The first 2,000 events show.
- **Mails** (`.eml`) open as text. The preview shows the subject, the people, the date, the message and the names of the attachments. The scripts of a mail never run. Pictures from the internet do not load until you accept them, as in the Markdown preview. The reason is that a server can see that you read the mail.
- **RTF** opens as a preview, with its fonts, colors and tables. Switch to Text to change the RTF code. RTF that ends with a zero byte, as some programs write it, also opens, and a save keeps the byte.

## Hex view

View ▸ Hex (⌃⌘X) shows the bytes of a file: their offset, their value in hex, and the same bytes as text. ⌃⌘X again goes back. A file that Kiri cannot show in another way opens in hex.

- It works for all files on this Mac, of any size. Kiri reads only the part on the screen.
- If the file has unsaved changes, Kiri asks to save them first.
- Move with the arrow keys, Page Up and Page Down. Tab goes between the hex values and the text. Select with ⇧ or a drag. ⌘C copies in the form of the column that has the keyboard.
- **Find** (⌘F) finds text, or bytes in hex, such as `FF D8 FF`. **Go to Offset** (⌘L) takes a number, or hex with `0x`.
- **To change bytes**, use View ▸ Enable Hex Editing… and read the warning. Then type hex digits, or text in the text column. New bytes replace old bytes, so the file keeps its length. Changed bytes have a mark. Undo works, and only a save changes the file.

## Programs and libraries

A program or a library shows a list of its symbols: functions and data. The Symbols / Hex switch in the top bar shows its bytes.

- **Formats:** Mach-O (macOS and iOS), ELF (Linux, and `.so` of Android), PE (Windows `.exe` and `.dll`), object files, and static libraries (`.a`, `.lib`).
- The top shows the type, the processor and the libraries that the file needs. If the file has code for more than one processor, you can select one.
- Filter by name, and by exported, imported or internal symbols. Click a header to sort. Names from Swift and C++ show in readable form.
- Double-click a symbol to see its bytes in hex. ⌘C copies the names of the selected symbols.
- Many programs have no internal symbols. Kiri then says so. On Windows they are in a separate `.pdb` file, which Kiri does not read.
- Kiri only reads the file. It never runs or loads it.

## Large files and live logs

- A file of 50 MB or more opens read-only, after a question. The viewer reads only the lines on the screen. Thus a file of many GB opens immediately and scrolls smoothly.
- The status bar shows the size. Kiri counts the lines in the background.
- Find searches the whole file on all processor cores, with match case and regular expressions. **Only matching lines** shows only the lines with a match, as `grep` does.
- You can use Go to Line, select text and copy text as in the editor.
- Kiri follows a file that grows. If you are at the end, you stay at the end, as with `tail -f`. If the file becomes shorter or a log rotates, the viewer starts again.
- Output that continues, such as `adb logcat | kiri -`, opens in the same viewer and is followed live.

## Pictures, videos, sounds and archives

These files open read-only in place of the editor. Kiri uses the first bytes of a file to find its type, not its name. A binary file of another type opens in the [hex view](#hex-view).

- **Pictures** (JPEG, PNG, GIF, WebP, HEIC, TIFF, AVIF, BMP and other formats of macOS) open at their actual size, or smaller to fit. Animated GIF, PNG and WebP files play.
- **Videos and sounds** (MPEG-4, QuickTime, MPEG and other formats of macOS) play in the system's player. The player loads only when a video opens, so the launch stays fast.
- **Sounds** play in the same player: MP3, AAC, M4A, WAV, AIFF, FLAC, CAF, Ogg (Vorbis, Opus and FLAC), AC-3, AU and other formats of macOS. WMA does not play and opens in hex.
- **MIDI files** (`.mid`) play with the instruments of macOS. Kiri shows the title, the length, the tempo and the tracks. Space plays and pauses. ← and → go 5 seconds back and forward.
- **Archives** (zip, also `.jar`, `.apk` and similar; tar; tar.gz; 7z; installer packages, `.pkg`) show their files as a tree. Each file shows its unpacked size, and each folder shows its total. Kiri does not unpack anything.

## Fonts and certificates

These files open read-only.

- **Fonts** (TrueType, OpenType, collections, WOFF and WOFF2) show a sample text in six sizes, the version, the designer and the license, and all characters. Click a character to see its name and code in the status bar. ⌘C copies it. If the file has more than one font, a menu selects one. Kiri does not install the font.
- **Certificates** (`.cer`, `.crt`, `.der`) show whose they are, who issued them, their dates, their key and their SHA-256 and SHA-1 fingerprints. A certificate in PEM form is text and opens in the editor.
- **Provisioning profiles** (`.provisionprofile`, `.mobileprovision`) show the app, the team, the dates, the number of devices, the entitlements and the certificates.
- Kiri shows what a certificate says. It does not check whether you can trust it.

## Office and iWork documents

Documents of Word, Excel, PowerPoint, Pages, Numbers and Keynote open read-only, in place of the editor. macOS Quick Look draws them, as in Finder. You do not need the app that made them.

- **Formats:** `.docx`, `.docm`, `.dotx`, `.dotm`, `.doc`, `.dot`, `.xlsx`, `.xlsm`, `.xltx`, `.xltm`, `.xls`, `.xlt`, `.pptx`, `.pptm`, `.ppsx`, `.ppsm`, `.potx`, `.potm`, `.ppt`, `.pps`, `.pot`, `.pages`, `.numbers` and `.key`. A text file with such a name opens as text.
- The status bar shows the app and the size ("Word · 38 KB").
- ⌘+, ⌘− and ⌘0, a pinch, or ⌘ and a scroll zoom a document. Slides zoom only with a pinch.
- A document with a password asks for it. Kiri does not get the password.
- When another program changes the file, Kiri shows it again. Slides stay at their place. Other documents go to the top.
- A web link opens in the browser. In an iWork file from before 2013, links do not work.
- A document that is damaged, or from Word 95, Excel 95 or older, shows a message. "Open in …" opens it in its own app, if you have one.
- Finder shows Kiri in Open With for these documents. Kiri does not become the default app.

macOS does not show all of some files. A line above the document then says what is missing, with "Open in …" if you have another app for the file:

- **Excel** (`.xlsx` and similar): rows after 4,096, columns after IV, and charts.
- **Old Excel** (`.xls`, `.xlt`): Kiri cannot check these files. The line always says that rows, charts and pictures can be missing.
- **Word** (`.docx` and similar): charts.

Other limits of Quick Look:

- The pages are white in all themes.
- You cannot select or copy text, and find does not open.
- Links to a file or to a mail address do nothing.
- The layout can be different from the app that made the document. A Word document shows without page breaks.
- An iWork document that is a folder (a package) does not open as a document.
- If a document is damaged in a way that Kiri does not see, Quick Look shows only its icon.

## PDFs

A PDF opens in place of the editor. You cannot change its text, but you can mark it, and add notes and text boxes. The pages are one below the other, as wide as the window, and white in all themes.

- The status bar shows the current page ("PDF · Page 3 of 12 · 2.4 MB"). ⌘L goes to a page.
- You can select and copy text, unless the file does not permit it.
- Find looks through all pages in the background, with match case, regular expressions and whole words. If a PDF has no text, for example a scan, the find bar shows "No text to find".
- A link in the file goes to its page. A web link opens in the browser. A link to a file or an app asks first. Scripts, programs, forms to send and print commands in a PDF never run.
- Form fields of the file show, but you cannot change them.
- A PDF with a password asks for it. Kiri never keeps the password.
- A PDF opens at the page and the zoom where you left it. It stays there when another program changes the file.
- Finder shows Kiri in Open With for PDFs. Kiri does not become the default app.

### Marks, notes and text boxes

The tools are in the Format menu and in the annotation bar. The button in the top bar and View ▸ Annotation Bar open the bar.

**Marks on the text**

Highlight (⌃⌘H), Underline (⌃⌘U) and Strikethrough are also in the menu of a right click on selected text.

- With text selected, a tool marks this text. Without a selection, the tool stays on and marks the text that you drag over.
- A mark can have a note. Select the mark and use Note. The mark then shows a small sign, and a click on it opens the note.

**Notes** (⌃⌘N)

- Turn on Note and click on the page. A card opens next to the icon, and you can type immediately. Escape or a click beside the card closes it. A click on the icon opens it again.
- An empty note disappears.
- The card also shows who wrote the note of another app, and the replies to it.

**Text boxes** (⌃⌘T)

- Turn on Text Box and click where the text starts, or drag to set the width. The text shows in its place, in Helvetica. The annotation bar has six sizes, from 10 to 36 points.
- The lines break at the same words while you type, after that, and in other apps.
- An empty text box disappears.
- Click a text box to select it, and click it again (or press Return) to change its text. Drag the handle on its left or right side to change its width.

**Pen** (⌃⌘I)

- Turn on Pen and draw on the page. The pen stays on until you turn it off or press Escape. A click makes a dot.
- The annotation bar has three widths: thin, medium and thick. Kiri uses the last one again.
- Kiri makes the line smooth while you draw. The line does not change when you release the mouse button.
- A line stays on the page where it starts. The part outside the page is cut.
- Each line is one annotation and one step for Undo. Click near a line to select it. Then you can move it, or change its color or its width.
- You can scroll and zoom while the pen is on.
- Kiri does not use the pressure of a pen or a trackpad.

**All annotations**

- There are five colors. Kiri uses the last one again for the next annotation.
- Click an annotation to select it, also one that another app made. Then select another color, or press ⌫ to delete it. You cannot change the color where Kiri could lose a part of the look, for example of a stamp, a transparent shape or a drawing with pressure. A deleted note takes the replies to it along.
- Drag a note, a text box or a drawing to move it, or use the arrow keys (with ⇧, ten times as far). It cannot leave its page. You cannot move the few from other apps that would get another shape in the file. You also cannot change their color, or the text of such a text box.
- Undo of a new color brings back the old color. A highlight or a shape of another app can then look a little different in the file, for example with rounder ends.
- In a few PDFs, an annotation of another app has no stored look, and each app draws it in its own way. When you change such an annotation, or delete it and use Undo, macOS stores a look for it. This look can be without a part, for example the line of a text box to a place on the page.
- Kiri does not change text that has a look that it cannot keep, for example a bold word or a border. A card says this. You can move and delete such notes and text boxes. A text box with a line to a place on the page can only be deleted.
- In a PDF that Kiri does not annotate, you can still open and read the notes.
- Escape first releases the selected annotation. Then it closes the bar and turns the tool off.
- Undo and Redo work for each change. A mark over several pages is one step, and so is all that you type in one note or text box until you close it. While you type, ⌘Z works on the text.
- The status bar shows the number of annotations ("PDF · Page 3 of 12 · 4 annotations · 2.4 MB").

### Saving a PDF

- Only a save changes the file, as for text. Kiri writes standard PDF annotations, so other apps show them. It does not write your name into them.
- Links, form values, notes, the outline and the annotations of other apps stay in the file.
- Kiri writes a new file and checks it first. If the new file is not correct, Kiri shows a message and your file does not change.
- ⌘S also saves the text that you are typing. You can continue to type.
- Unsaved annotations survive a crash, for a PDF of up to 50 MB. This includes text that you were typing.
- If another program changes the file, unsaved annotations stay, and the next save asks. Revert does not replace unsaved annotations with a file that is empty or is not a PDF.

Kiri does not annotate these PDFs. The annotation bar shows the reason.

| PDF | Reason |
|---|---|
| Signed | A change makes the signature invalid. **Annotate a Copy** opens a copy that is not saved yet and has no valid signature |
| Encrypted, also if it opens without a password | A save could remove the encryption |
| Its author does not permit annotations | Kiri respects this |
| Larger than 256 MB | Kiri does not keep it in memory |

## Zoom

Pinch on the trackpad, or scroll with ⌘.

- **Text** (the editor, a large file, the hex view, the lists of an archive and of a program, a preview, a font, a certificate, a CSV table): the text size changes in all windows, from 60% to 300%. ⌘+ and ⌘− change it in steps. ⌘0 restores it.
- **Pictures, videos and SVG pictures** zoom around the pointer. ⌘+, ⌘− and ⌘0 also work. Double-click to fit the picture again. Drag to move a zoomed picture.
- **PDFs** zoom around the pointer. ⌘+ and ⌘− also work, and ⌘0 shows the actual size. Double-click beside the text to fit the width again.
- **Mermaid diagrams** zoom separately from the page. Pinch or ⌘-scroll over the diagram, or use the buttons that appear when the pointer is on it. Drag or scroll to move a zoomed diagram. Double-click it, or click the percentage, to restore it. If the diagram has the keyboard (Tab), use +, −, 0 and the arrow keys.

## Status bar

The status bar floats over the bottom of the text.

- It shows the language, the position of the caret, the indentation, the encoding and the line endings.
- Click the language for the language picker. Click the position for Go to Line. The indentation, the encoding and the line endings are menus.
- In the hex view it shows the offset, the number of selected bytes, and whether typing changes the bytes.
- For a CSV table it shows the language, the separator (a menu), the number of rows, and Clear Filters while a filter is on.
- A selection shows its length ("Ln 12, Sel 5").
- The bar fades to about one third while you type or scroll. It returns after one second, or when the pointer comes near. It does not fade with Reduce Motion or Increase Contrast.

## Themes and animations

- Kiri has six color themes: Honey, Matcha, Sakura, Tide, Lavender and Graphite. Each has a light, a dark and a high-contrast version. The Dock icon follows the theme.
- In Settings, point at a theme to see it in all windows. Click to keep it.
- A change of the theme, or between light and dark, fades over a quarter of a second.
- **Typing animations** (on by default): the caret glides, the current line moves smoothly, the matching bracket pulses, and new syntax colors fade in.
- Kiri follows Reduce Motion, Reduce Transparency and Increase Contrast. With Reduce Motion, items fade but do not move. Motion: Off turns off all animations.

## Settings

Settings (⌘,) has two panes.

**General** (⌘1) has six groups:

| Group | Settings |
|---|---|
| Appearance | Theme, light or dark |
| Editor | Font, text size, wrap lines, indentation, reopen at launch, reopen subfolders |
| Motion | Motion, typing animations |
| Updates | Automatic checks, What's new |
| Privacy | Crash reports, usage analytics, pictures from elsewhere in previews, Send Feedback… |
| Command line tool | The state of the `kiri` command, and Install… |

You can use each installed monospaced font. The default is SF Mono.

**Shortcuts** (⌘2) lists all menu commands with their keys.

- Search by name, by menu or by key ("⌘K").
- Click a key, or press Return on its row, then press the new key. ⌫ removes the key, Return restores the default, and Escape cancels.
- Kiri refuses a key that types text and a key that macOS uses (⌘Q, ⌘Space). If another command has the key, Kiri asks first.
- A changed key has an amber outline and a reset arrow. Reset All… restores all defaults.
- The menus, the palette, the tooltips and Help ▸ Keyboard Shortcuts show the new keys immediately.

## Updates, feedback and privacy

- Kiri checks for updates once a day. Kiri ▸ Check for Updates… checks immediately. Kiri verifies the signature of a new version and installs it when you quit.
- After an update, the first editor shows what changed, one time. You can turn this off in the notice or in Settings ▸ Updates. Help ▸ What's New in Kiri shows it again.
- Help ▸ Send Feedback… sends a note. The note is anonymous, unless you add your email address to get an answer. It includes a screenshot only if you turn that on, and you see the screenshot first.
- Kiri asks "What is missing in Kiri?" one time, over the editor, on the third day that you open a file. Answer… opens the feedback form. Not now, Escape or an edit closes the question. Kiri does not ask if you already sent feedback with version 1.0.1 or later, or if crash reports and usage analytics are both off.
- Help ▸ Discuss Kiri on GitHub opens the public discussion "What is missing in Kiri?" in the browser. You need a GitHub account to write there.
- Anonymous crash reports and usage counts each have a switch in Settings ▸ Privacy. They never contain file names, paths or text. See [what Kiri collects](https://kiri.hellsoft.se/privacy.html).
