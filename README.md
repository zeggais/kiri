# Kiri

[![Latest release](https://img.shields.io/github/v/release/ErikHellman/kiri?label=release&color=E09A2D)](https://github.com/ErikHellman/kiri/releases/latest)
[![CI](https://github.com/ErikHellman/kiri/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/ErikHellman/kiri/actions/workflows/ci.yml)
[![Downloads](https://img.shields.io/github/downloads/ErikHellman/kiri/total?color=995A05)](https://github.com/ErikHellman/kiri/releases)
![macOS 26+](https://img.shields.io/badge/macOS-26%2B-3B2A2F?logo=apple)
[![License: MIT OR Apache-2.0](https://img.shields.io/badge/license-MIT%20OR%20Apache--2.0-6B8E23)](#license)

A beautiful text editor for quick edits. **[kiri.hellsoft.se](https://kiri.hellsoft.se)** · **[Download for Mac](https://github.com/ErikHellman/kiri/releases/latest)**

[![Kiri opens a PDF, a CSV file, an Excel sheet, a zip archive, a 629 MB log, a program and a file on a server](docs/promo/ad.webp)](https://kiri.hellsoft.se/#tour)

Kiri is a native text editor for macOS 26. It is made for quick edits: open a file, change it, and go back to work. It starts in about half a second, colors the syntax of common languages and opens files of any size. It does not replace an IDE.

## Screenshots

<p>
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/09-readme-editor-dark.webp">
  <img alt="A Swift file in Kiri, with tabs and the folder sidebar" src="docs/screenshots/08-readme-editor-light.webp">
</picture>
</p>

The editor, with tabs and a folder sidebar. Kiri has a light and a dark look.

![A Markdown file in Kiri, with the text on the left and the preview on the right](docs/screenshots/10-readme-markdown.webp)

Markdown with the preview beside the text: View ▸ Preview to the Side (⌥⌃⌘P). The preview follows your typing.

<table>
  <tr>
    <td width="50%"><img alt="A CSV file in Kiri as a table, sorted by one column and filtered by another" src="docs/screenshots/11-readme-csv.webp"></td>
    <td width="50%"><img alt="A YAML file on another computer in Kiri, with the remote folder in the sidebar" src="docs/screenshots/12-readme-ssh.webp"></td>
  </tr>
  <tr>
    <td>A CSV file as a table, with a sort and a filter</td>
    <td>A file on another computer, over SSH</td>
  </tr>
</table>

## Contents

- [Screenshots](#screenshots)
- [Features](#features)
- [Keyboard shortcuts](#keyboard-shortcuts)
- [Command line](#command-line)
- [Build](#build)
- [Repository layout](#repository-layout)
- [Documentation](#documentation)
- [License](#license)

## Features

[docs/FEATURES.md](docs/FEATURES.md) describes each feature in detail.

**Files**

- **All text files.** Kiri detects the encoding and the line endings, and a save keeps them.
- **Explicit save.** Only a save changes your file. Unsaved text survives a crash.
- **Large files and live logs.** A log of many GB opens immediately, read-only. Kiri can search it and follow it while it grows.
- **Pictures, videos, sounds, MIDI and archives** (zip, tar, 7z, pkg), read-only.
- **Hex view** for all files. You can also change the bytes.
- **Symbols of programs and libraries** of macOS, Linux, Android and Windows.
- **Fonts, certificates and provisioning profiles**, read-only.
- **Word, Excel, PowerPoint, Pages, Numbers and Keynote documents**, read-only, as Quick Look of macOS shows them.
- **Files on other computers.** Open, edit and save files and folders over SSH, with the hosts and keys that your `ssh` already uses. Follow a live log. Save with sudo when the host asks for it.
- **PDFs** with find, Go to Page and links. Mark the text, add notes and text boxes, draw with a pen, and save it all in the file.

**Windows**

- **Tabs** in one window. A file that opens never makes a new window.
- **Side by side.** Show two tabs, or a text and its preview, in one window.
- **Folder sidebar** with a preview tab, search, rename, new files and the git status of each file.

**Editing**

- **Syntax highlighting** with Tree-sitter for Swift, JSON, YAML, Markdown, JavaScript, TypeScript, TSX, Python, shell, HTML, CSS, Go, Rust, Java, Kotlin, C#, C, C++ and Zig. A small lexer colors TOML, INI, XML, SQL and more.
- **[Python language servers](docs/FEATURES.md#python-language-servers)** for inline diagnostics, Control-click navigation and word completion. Hover over underlined text to read the diagnostic. Use LSP ▸ Environment & Packages… to attach a virtual environment and search its installed packages. Select LSP ▸ Start ty or Choose Server… once per project. You can follow definitions across Python files with successive Control-clicks.
- **Multi-line editing** with many carets.
- **Find and replace** with regular expressions.
- **Command palette** for files, tabs, commands and lines.
- **Git blame**, **git changes** in the gutter with Revert and in the sidebar, and the **git branch** in the top bar.
- **Markdown preview** with tables, task lists, front matter and Mermaid diagrams.
- **CSV files as a table** that you can sort and filter by its columns.
- **Previews of calendars (`.ics`), mails (`.eml`) and RTF.**

**Look and settings**

- **Honey and Liquid Glass design** with six color themes, in light, dark and high contrast.
- **Zoom** with a pinch, or with ⌘ and a scroll, for text, pictures, PDFs and diagrams.
- **Custom keyboard shortcuts** for all menu commands.
- **Accessibility:** Kiri follows Reduce Motion, Reduce Transparency and Increase Contrast, and works with VoiceOver.
- **Automatic updates** with verified signatures. Crash reports and usage counts are anonymous, and each has a switch. See [what Kiri collects](https://kiri.hellsoft.se/privacy.html).

## Keyboard shortcuts

Settings ▸ Shortcuts changes these keys, and gives keys to commands that have none. Help ▸ Keyboard Shortcuts (⌘?) lists all of them.

**Files and tabs**

| Keys | Action |
|---|---|
| ⌘N or ⌘T | New tab |
| ⌘O | Open a file, as a tab |
| ⇧⌘O | Open a folder, in a new window with a sidebar |
| ⌥⌘O | Open a file or folder on a host, over SSH |
| ⌘S / ⇧⌘S | Save / Save As |
| ⌘W / ⇧⌘W / ⌥⌘W | Close the tab / the window / all |
| ⇧⌘] / ⇧⌘[ (or ⌃⇥ / ⌃⇧⇥) | Next / previous tab |
| ⌘1–⌘9 | Go to a tab |

**Find and go to**

| Keys | Action |
|---|---|
| ⌘K or ⌘P | Command palette. Type `>` for commands only, `:` for a line |
| ⌘F / ⌥⌘F | Find / find and replace. In the bar: Return and ⇧Return for next and previous, Tab between the fields, Esc to close |
| ⌘G / ⇧⌘G | Next / previous match, also when the bar is closed |
| ⌘E / ⌘J | Use the selection as the search text / scroll to the selection |
| ⌘L | Go to a line: `:12`, or `:12:5` for line and column. In a PDF: go to a page |

**Edit**

| Keys | Action |
|---|---|
| ⇥ / ⇧⇥ | Indent / outdent, with the indentation of the file. ⌥⇥ types a tab character |
| ⌘] / ⌘[ | Shift lines right / left |
| ⌘/ | Comment or uncomment the selected lines |
| ⌃⇧↑ / ⌃⇧↓ | Add a caret on the line above / below. The opposite key removes the last one |
| ⌃⇧-click | Add or remove a caret at any position |
| ⌃⌘M | Multi-line editing on / off. When it is on, ⇧↑ and ⇧↓ also add carets. Esc goes back to one caret |
| ⌃⌘L | Language picker |
| ⌃⌘H / ⌃⌘U | Highlight / underline the selected text of a PDF. If no text is selected, the tool stays on for the text that you drag over |
| ⌃⌘N / ⌃⌘T | Add a note / a text box to a PDF, where you click |
| ⌃⌘I | Draw on a PDF with the pen. The pen stays on until you press Escape |

**View**

| Keys | Action |
|---|---|
| ⌃⌘S | Show / hide the folder sidebar |
| ⇧⌘E | Move the keyboard between the sidebar and the editor |
| ⌘\\ | Split the editor / close the split |
| ⌥-click, ⌥↩ | Open a file (sidebar, palette) or a tab to the side |
| ⌥⌘← / ⌥⌘→ | Move the keyboard to the left / right side |
| ⌃⌘P | Preview / text, for Markdown, SVG, CSV, calendars, mails and RTF |
| ⌥⌃⌘P | Preview beside the text |
| ⌃⌘X | Hex view / back |
| ⌃⌘W | Wrap lines |
| ⌘+ / ⌘− / ⌘0 | Bigger / smaller / actual size |

**Git**

| Keys | Action |
|---|---|
| ⌃⌘B | Git blame on / off |
| ⌥⌃⌘B | Show the commit of the current line |
| ⌃⌥↓ / ⌃⌥↑ | Next / previous change since the last commit |
| ⌥⌃⌘C | Show the change at the caret as committed, to revert it |

**App**

| Keys | Action |
|---|---|
| ⌘, | Settings. In the window, ⌘1 is General and ⌘2 is Shortcuts |
| ⌘? (⇧⌘/) | Keyboard Shortcuts window |

**In the sidebar**

| Keys | Action |
|---|---|
| Arrows, or type a name | Select a row |
| Space | Show the file in the preview tab |
| Return | Open the file to edit it |
| ⌘F, then ⌘G / ⇧⌘G | Find a file or folder by name, then go to the next / previous one |
| Esc | Go back to the editor |

Notes:

- These are the keys of a U.S. keyboard. On other layouts macOS moves some of them. For example, on a Swedish keyboard ⌘/ is ⌘´ and ⌘\\ is ⌘'. The menus show the key that works. A key that you set does not move.
- If ⌘? opens the Help menu, the macOS shortcut "Show Help menu" is on. Select Keyboard Shortcuts in that menu, or turn the macOS shortcut off in System Settings ▸ Keyboard ▸ Keyboard Shortcuts ▸ App Shortcuts.
- All other commands are in the menus, and thus also in the palette. ⌃F2 moves the keyboard to the menu bar.

## Command line

To install the `kiri` command, select **Kiri ▸ Install Command Line Tool…**. The command is a link from `/usr/local/bin/kiri` to a script in the app. macOS can ask for an administrator password. To make the link yourself:

```sh
sudo ln -sf /Applications/Kiri.app/Contents/Resources/kiri /usr/local/bin/kiri
```

Help ▸ Command Line Tool and `kiri --help` show the same information as this section.

```sh
kiri                        # open Kiri
kiri notes.md todo.txt      # open files as tabs in the front window
kiri src/main.swift:42:5    # open at line 42, column 5 (or only :42)
kiri ~/project              # open a folder in a new window with a sidebar
kiri myhost:/etc/hosts      # open a file on a host over SSH; ~/ is your home folder there
kiri me@myhost:~/site       # open a folder on a host, in a new window with a sidebar
kiri new.md                 # a file that does not exist opens empty, and a save creates it
kiri -n file.txt            # open in a new window
kiri -w file.txt            # wait until the tab is closed
kiri -- -odd-name.txt       # all text after -- is a path, also if it starts with -
kiri --version              # the version (-v); --help (-h) shows the help
```

To use Kiri as your editor:

```sh
export EDITOR="kiri -w"
git config --global core.editor "kiri -w"
```

If Kiri runs already, the command uses it. [ARCHITECTURE.md](ARCHITECTURE.md#12-the-kiri-command) describes how the script and the app communicate.

### Piping into Kiri

`-` reads standard input.

- Output that ends within one second opens in a new untitled tab. You can edit and save it.
- Output that continues opens in the read-only viewer for large files. Kiri follows it until the command ends or you press Ctrl+C.

```sh
git diff | kiri -                      # the diff in a new untitled tab
pbpaste | kiri -                       # the text of the clipboard
curl -s https://api.github.com/zen | kiri -
adb logcat | kiri -                    # the log of an Android device, live
tail -f /var/log/system.log | kiri -   # a log file, live
```

## Build

You need macOS 26, Xcode 26 or later, and XcodeGen.

```sh
brew install xcodegen
scripts/build.sh            # Release build in build/Kiri.app, ad-hoc signed
scripts/build.sh --install  # also copy it to /Applications
scripts/dmg.sh --build      # also pack it into build/Kiri-<version>.dmg
```

The first build downloads the Tree-sitter grammars. This is about 1.4 GB of git history and takes several minutes. SwiftPM keeps them in `~/Library/Caches/org.swift.swiftpm`, so later builds start in seconds.

To develop, generate the project and open it in Xcode:

```sh
cd App && xcodegen && ../scripts/packages.sh lock && open Kiri.xcodeproj
```

- **Generated files:** `Kiri.xcodeproj` and `Info.plist` come from `App/project.yml`. They are not in git.
- **Signing:** set `DEVELOPMENT_TEAM` in `App/project.yml` for Xcode, or `SIGN_IDENTITY` for `scripts/build.sh`.
- **Locked packages:** `App/Package.resolved` and `KiriKit/Package.resolved` lock each Swift package to a commit. A build fails if it needs a different commit. Thus a moved version tag cannot change the build. After you change a version in `App/project.yml` or `KiriKit/Package.swift`, run `scripts/packages.sh update`, review the result and commit both files.
- **Disk image:** `scripts/dmg.sh` needs Python 3.10 or later. It installs a pinned [dmgbuild](https://github.com/dmgbuild/dmgbuild) into `build/dmg-venv`. `--open` mounts the result.
- **Release:** a version tag starts the release workflow on GitHub. See [docs/RELEASING.md](docs/RELEASING.md).

To run the unit tests, on macOS or Linux:

```sh
cd KiriKit && swift test
```

[docs/TESTING.md](docs/TESTING.md) describes all tests, also the self-tests that run in the app.

## Repository layout

| Folder | Content |
|---|---|
| `App/` | The macOS app (`Kiri/`), the video player framework (`KiriVideo/`), the `kiri` and `kiri-askpass` scripts (`CLI/`) and the XcodeGen spec |
| `KiriKit/` | A Swift package with the logic and the design system: `KiriKit`, `KiriSyntax` and `KiriMarkdown` |
| `docs/` | Documentation, screenshots, promotional graphics and the release notes |
| `scripts/` | Build, release, icon, theme and test-data scripts |
| `site/` | The website, [kiri.hellsoft.se](https://kiri.hellsoft.se). A push to `main` publishes it |
| `.github/` | CI, the nightly build, the release and the website workflows |

## Documentation

| Document | Content |
|---|---|
| [ARCHITECTURE.md](ARCHITECTURE.md) | Modules, main objects, data flows, threads, storage and limits, with diagrams |
| [docs/FEATURES.md](docs/FEATURES.md) | The behavior of each feature |
| [docs/DESIGN.md](docs/DESIGN.md) | The design language: colors, type, glass, motion and components |
| [docs/TESTING.md](docs/TESTING.md) | Unit tests, self-tests, picture flags and fake logs |
| [docs/RELEASING.md](docs/RELEASING.md) | Signing, notarization, releases and updates |
| [SECURITY.md](SECURITY.md) | How to report a vulnerability |
| [AGENTS.md](AGENTS.md) | Rules for coding agents |

## License

Kiri is free and open source, licensed under either of

- Apache License, Version 2.0 ([LICENSE-APACHE](LICENSE-APACHE) or <https://www.apache.org/licenses/LICENSE-2.0>)
- MIT license ([LICENSE-MIT](LICENSE-MIT) or <https://opensource.org/licenses/MIT>)

at your option.

Unless you explicitly state otherwise, any contribution intentionally submitted for inclusion in Kiri by you, as defined in the Apache-2.0 license, shall be dual licensed as above, without any additional terms or conditions.

Nunito is licensed under the SIL Open Font License 1.1 (`KiriKit/Sources/KiriKit/Fonts/OFL.txt`). Tree-sitter grammars and queries are MIT licensed (`KiriKit/Sources/KiriSyntax/Queries/LICENSES.txt`).
