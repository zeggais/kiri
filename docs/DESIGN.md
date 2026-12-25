# Design language

Kiri uses **Honey**, the design language from Ting, together with **Liquid Glass**, Apple's material in macOS 26. The code is in `KiriKit/Sources/KiriKit`. Debug builds have a Style Gallery window (`StyleGallery`) that shows the tokens and the components.

This file describes how things look and react. [FEATURES.md](FEATURES.md) describes what the features do. [ARCHITECTURE.md](../ARCHITECTURE.md) describes the code.

**Before you add UI, read sections 1 to 6.** If you add a new pattern, describe it here in the same pull request.

- [1. Principles](#1-principles)
- [2. Liquid Glass in Honey](#2-liquid-glass-in-honey)
- [3. Color tokens](#3-color-tokens)
- [4. Type](#4-type)
- [5. Shape and layout](#5-shape-and-layout)
- [6. Motion](#6-motion)
- [7. Using the kit](#7-using-the-kit), then each part of the app:
  [status bar](#the-status-bar),
  [folder sidebar](#the-folder-sidebar),
  [settings](#settings),
  [shortcuts pane](#settings--shortcuts),
  [first-run hint](#first-run-hint),
  [bars over the editor](#bars-over-the-editor-find-the-command-palette-and-the-language-picker),
  [command palette](#the-command-palette),
  [git blame](#git-blame),
  [git changes](#git-changes),
  [git branch](#git-branch),
  [Markdown preview](#markdown-preview),
  [CSV table](#csv-table),
  [viewers](#viewers),
  [PDFs](#pdfs),
  [zoom](#zoom),
  [disk image](#disk-image)

## 1. Principles

- **Warm, not sweet.** Cream and honey surfaces, plum-brown ink and one amber accent. No gradients on the chrome.
- **Glass for chrome, paper for text.** Tabs, toolbar buttons, the status bar, find and the command palette are warm glass. The document is on a solid `surface` panel. Text that people read or edit is never on a blurred background.
- **Shape shows state.** A control changes its shape when its meaning changes. For example, the dot for unsaved changes becomes a close button. Color alone never shows a state.
- **Spring, then settle.** A change of shape uses a spring of about 380 ms with a small overshoot. Hover and color changes take less than 200 ms.
- **Respect the user's settings.** Follow Reduce Motion, Reduce Transparency and Increase Contrast. Keep WCAG 2.2 AA contrast in light and dark.

## 2. Liquid Glass in Honey

| Kind | Material | Use |
|---|---|---|
| `chrome` | `Glass.regular` with 35% `surface` tint | Tab strip, icon buttons, status bar, search field, toasts |
| `honey` | `Glass.regular` with 32% `accent` tint | A selected or active item on glass |
| `prominent` | `Glass.regular` with `accent` tint and `accent-fg` text | The primary action when it has work to do: Save with unsaved changes |
| `tinted(color, foreground:)` | Any tint | Special cases |

- Use `.honeyGlass(kind, in: shape)` or `radius:`. Controls use `interactive: true`, so the glass reacts to the pointer.
- Put glass items that are side by side in a `HoneyGlassGroup` (a `GlassEffectContainer` with a 10 pt gap). They then blend and do not stack their blurs.
- With **Reduce Transparency** or **Increase Contrast**, each glass surface becomes a solid fill (`surface-2`, `accent-soft` or `accent`) with a `line` outline. The outline is 2 pt with Increase Contrast.
- Never put glass on glass. Never put body text on glass.
- Glass over content that does not follow the theme, such as the white pages of a PDF in a dark theme, gets a layer of 84% `surface` (`honeyGlassOverAnyColor` in the environment). Thus the text on the glass is always readable.

## 3. Color tokens

The values are in `Honey.swift`. They come from Ting, and Kiri adds the tokens for the editor. Each token also has high-contrast values.

| Token | Light | Dark | Use |
|---|---|---|---|
| `canvas` | `#F5EEE1` | `#16120E` | Window background behind the floating panels |
| `surface` | `#FFFCF6` | `#251F18` | The editor panel, dialogs |
| `surface-2` | `#F2E8D6` | `#30281F` | Hover fills, chips, solid glass fallback |
| `surface-3` | `#EADCC4` | `#3B3127` | Pressed fills |
| `line` | `#E8DAC3` | `#3A3027` | Hairlines |
| `fg` | `#3B2A2F` | `#F6ECE0` | Text |
| `fg-muted` | `#76615A` | `#B5A492` | Secondary text (≥ 4.5:1) |
| `accent` | `#E09A2D` | `#F2A93B` | Primary fills, the dirty dot |
| `accent-fg` | `#2A1A08` | `#2A1A08` | Text on `accent` (never white on amber) |
| `accent-ink` | `#995A05` | `#F5B656` | Accent text and icons on surfaces |
| `accent-soft` | `#FBE7C2` | `#47331A` | Selected tab, tints |
| `focus` | `#B8700E` | `#F2A93B` | Focus rings |
| `danger` / `danger-fill` | `#C2412D` / `#C2381C` | `#FF8A70` / `#C8432A` | Destructive text / fills |
| `ok` | `#357A4E` | `#7FD09A` | Saved |
| `selection` | `#F6D9A0` | `#5C4220` | Selected text (`fg` ≥ 7:1 on it) |
| `current-line` | `#FAF3E6` | `#2C251D` | The line of the caret |
| `gutter` | `#7F6A5F` | `#9C8B7C` | Line numbers (≥ 4.5:1 on `surface` and `current-line`). The current line's number is `fg` |
| `caret` | = `focus` | = `focus` | The insertion point (≥ 3:1) |

`HoneyTests` checks the contrast of these tokens in light, dark and both high-contrast modes.

### 3.1 Syntax colors

- Each syntax color has a contrast of at least 4.5:1 on `surface` and `current-line`, and at least 7:1 in the high-contrast modes. `SyntaxContrastTests` checks all four modes.
- Markdown headings and `**strong**` text are also bold, and `*emphasis*` is italic. Thus color is never the only sign.

| Token | Light | Dark | HC light | HC dark | Used for |
|---|---|---|---|---|---|
| `syn-keyword` | `#9B2C6E` | `#F08BC0` | `#8D2864` | `#F6A8D0` | Keywords, word operators, built-in variables (`self`) |
| `syn-string` | `#4E7A1F` | `#A8D58A` | `#395917` | `#BFE6A8` | Strings, Markdown code |
| `syn-number` | `#A34F00` | `#F5B656` | `#7F3E00` | `#FFC978` | Numbers, booleans, constants |
| `syn-comment` | `#7C6A5F` | `#A08E7E` | `#5B4E46` | `#C9BAAC` | Comments, block quotes |
| `syn-function` | `#1F6F8B` | `#7FC6E0` | `#18566C` | `#A6DCEE` | Functions and methods, links |
| `syn-type` | `#6A3FA0` | `#C3A6F5` | `#562F87` | `#D8C4FA` | Types, constructors, namespaces |
| `syn-property` | `#8A4B2A` | `#F0A07A` | `#6E3A1F` | `#F7BFA0` | Properties, fields, keys |
| `syn-tag` | `#B23A2A` | `#FF8A70` | `#8F2F22` | `#FFB3A0` | HTML/XML tags |
| `syn-attribute` | `#8A5A00` | `#F2C46B` | `#6E4800` | `#F7D592` | Attributes, decorators |
| `syn-punctuation` | `#76615A` | `#B5A492` | `#5D4D47` | `#D5C7B8` | Brackets, delimiters, operators |
| `syn-heading` | `#995A05` | `#F5B656` | `#744404` | `#FFC978` | Markdown headings, TOML/INI sections |
| `syn-escape` | `#A8327A` | `#F7A8D8` | `#8B2965` | `#FAC4E4` | Escapes, regexes, special punctuation |

- `KiriSyntax` parses with Tree-sitter. A small lexer in KiriKit handles the other formats. [ARCHITECTURE.md](../ARCHITECTURE.md#syntax-highlighting) describes the process.
- `SyntaxKind(capture:)` maps the capture names of the grammars to these tokens.

### 3.2 Color themes

Honey is the default theme. The others are **Matcha**, **Sakura**, **Tide**, **Lavender** and **Graphite**. A theme gives new values to the tokens above. The code uses `Honey.fg` or `Color.honeyAccent` and never names a theme.

- `scripts/themes/make-themes.py` generates the themes from Honey in the OKLCH color space:
  - The neutral colors get the hue and chroma of the theme.
  - The accent colors get the accent hue of the theme.
  - The syntax colors turn a little.
  - The lightness stays, and then changes only as much as the contrast rules of this section need.
- The script writes `KiriKit/Sources/KiriKit/HoneyThemes.swift` and `scripts/themes/themes.json`. Do not edit these files by hand. `HoneyTests` checks each theme.
- `Honey.theme` is the current theme. SwiftUI colors read it through an `@Observable` object, so the views draw again after a change. AppKit colors (`NSColor.honey`) read it when they draw. The editor draws again on `.honeyThemeDidChange`.
- `danger`, `danger-fill` and `ok` are the same in all themes.
- The Dock icon follows the theme. `scripts/icon/kiri-icon.mjs` draws one icon for each theme into `App/Kiri/ThemeIcons`, and `ThemeController` sets `NSApp.applicationIconImage`. Finder always shows the Honey icon, because macOS has no alternate icons for Mac apps.

### 3.3 Colors in a file

Annotations on a PDF are in the file, on a page that is white in all themes. Thus their colors are not theme tokens. The same five colors apply in all themes, light and dark (`MarkColor`, `Honey.markYellow` and the others).

| Color | `fill` | `ink` | `text` |
|---|---|---|---|
| Yellow | `#FFE066` | `#B97700` | `#8F5700` |
| Green | `#B9ECA8` | `#2F8A43` | `#23713A` |
| Blue | `#AEDBFF` | `#1F6FC4` | `#1A5FAA` |
| Pink | `#FFC4DD` | `#D0337A` | `#B02565` |
| Purple | `#DDCBFF` | `#7B4FD0` | `#6A3FC0` |

- `fill` is the color of a highlight and of the icon of a note. A highlight multiplies into the page. Black text has a contrast of at least 12:1 on it.
- `ink` is the color of an underline, a strikethrough or a line of the pen. It has a contrast of at least 3:1 on white.
- `text` is the color of a text box, and of the lines on the icon of a note. It has a contrast of at least 5.5:1 on white.
- `PageMarksTests` and `PageNotesTests` check them.
- Color is not the only sign. Each color has a name in its tooltip and for VoiceOver ("Yellow highlight").

## 4. Type

- **Nunito** for the interface: `Font.honey(.body, weight:)`. The license is OFL. The weights 400, 600, 700 and 800 are in `KiriKit/Sources/KiriKit/Fonts`.
- **Sizes (pt):** 12 caption, 13 meta, 15 body, 17 panel title, 20 view title, 26 heading.
- **Weights:** 400 body, 600 secondary emphasis, 700 buttons and tab titles, 800 titles and section labels. A section label is 11.5 pt, uppercase, with +0.06 em spacing.
- **SF Mono, 13 pt,** for the editor and for code. The user can select another font in Settings ▸ Font. The list has each installed family whose letters all have the same width.
- `EditorFont` makes all fonts of the editor: the text, bold headings and the line numbers. A missing family becomes SF Mono. `Font.honeyMono()`, for code in the interface, is always SF Mono.
- **Slanted text** (`Font.honeyOblique`) means that something is temporary. Today only the title of a preview tab uses it. Nunito has no italic, so the code shears the upright font by `Honey.obliqueShear` (0.2, about 11°).
- `Honey.textScale` scales all text, because macOS has no Dynamic Type.

## 5. Shape and layout

- **Radii** (`Honey.Radius`): 20 panels, 16 cards, 12 controls, 8 small. Buttons, chips and tabs are pills.
- **Window:** the title bar is hidden, and the traffic lights are on the `canvas`. The editor and the sidebar are floating panels with a 20 pt radius and a 10 pt inset. `honeyPanel()` gives them a warm shadow with two layers, or a 2 pt outline with Increase Contrast. The shape of the panel casts the shadow, not the views on it.
- **Top row:** the glass tab strip and the buttons are on the canvas, above the editor panel. The empty canvas and the git branch work as the title bar: a drag moves the window, and a double-click follows the setting of macOS.
- **Status bar:** a glass capsule that floats over the bottom of the editor panel.

### Tabs

- The tabs are Kiri's own, not the window tabs of macOS. A window shows one of its documents, or two side by side. Each tab has its own editor.
- [ARCHITECTURE.md](../ARCHITECTURE.md#4-windows-tabs-and-documents) lists the actions that make a new window.
- ⌘W closes the tab. If it has unsaved changes, Kiri shows the tab first and then asks. ⇧⌘W and the close button close the window and ask about each tab with changes. The last tab closes its window.
- One amber pill marks the selected tab. It is a single view behind the row of tabs (`HoneyTabStrip`). It slides to the new tab in both directions.

### Side by side

A window shows a maximum of two tabs. Each is on its own solid panel, with `Honey.gap` of canvas between them. There is one tab strip.

- **The side with the keyboard** is the selected tab. Its panel has a thin `accent` edge (1.5 pt, 75%). The Save button, the Text / Preview switch, the window title, the edited dot and the menus apply to it.
- **The other tab** is *beside* it. In the strip it has a quieter `surface-2` fill and a small `rectangle.split.2x1` symbol in place of the close button. VoiceOver reads "Beside". Its status bar stays faded.
- Nothing moves on the screen when the keyboard goes to the other side.
- The same file is never on both sides. If you open a file that shows already, it gets the keyboard.

**How a split starts and ends**

- Split Editor (⌘\\) shows the previous tab on the right, and the keyboard stays. With one tab, it opens Go to File. Escape then leaves the window as it was. ⌘\\ again keeps only the side with the keyboard.
- *Open to the Side* shows a file or tab on the side without the keyboard, and the keyboard goes with it. While you hold ⌥ in the palette, its footer shows "⌥↩ to the side".
- A tab that you drag shows on the half where you drop it. Files from Finder split the window only in the outer thirds. In the middle third they open as tabs.
- During a drag, the target side is under `chrome` glass with `accent-soft`, a 2 pt `focus` outline and a half-rectangle symbol.
- A tab that shows and then leaves the window ends the split. So does Merge All Windows.

**The edge between the sides**

- It is the gap itself, with the column-resize pointer and the grip of the sidebar edge.
- Each side keeps at least 220 pt. A double-click makes both sides equal.
- VoiceOver reads it as a slider, "Left side's width", with the action Half and Half.
- If the window is too narrow, it becomes wider within its screen. If the screen has no space, Kiri beeps and does not split.

**Tabs in a split**

- ⌘W closes the tab with the keyboard. Its side then shows the neighbour, never the tab beside it. If only one tab is left, it gets the full window.
- ⌘1–⌘9 show a tab on the side with the keyboard. If the tab is on the other side, it gets the keyboard. ⌃⇥, ⌃⇧⇥, ⇧⌘] and ⇧⌘[ do not stop at the tab beside.
- There is one preview tab for each window. A click in the sidebar shows the file on the side with the keyboard. If the preview tab is on the other side, the two tabs change places.

**Preview to the Side** (⌥⌃⌘P)

- The text is on the left and its preview is on the right. The preview renders again 150 ms after the last key and keeps its position.
- ⌥⌘← and ⌥⌘→ move the keyboard. ⌃⌘P shows the preview in place of the text and ends the split. Another tab also ends it.

**Motion**

- A new side comes in from its own edge with `Honey.shape`. Swap Sides moves the two sides past each other. With reduced motion they fade. With Motion: Off they change immediately.
- The side that stays keeps its editor view, so it does not draw again.

## 6. Motion

| Token | Value | Use |
|---|---|---|
| `Honey.quick` | 140 ms ease-out | Color, opacity, hover |
| `Honey.medium` | 240 ms | Small movements, and chrome that fades, such as the status bar |
| `Honey.shape` / `.honeySpring` | Spring, 0.38 s, damping 0.72 | Changes of shape, panels |

**Motion levels** (`HoneyMotionLevel`)

| Level | Effect |
|---|---|
| `system` (default) | Follows Reduce Motion |
| `full` | All animations |
| `reduced` | No movement and no overshoot, only quick fades |
| `off` | No animation. `honeyRoot` sets this at the root |

### Signature components

1. **Sliding selection pill** for tabs and segmented controls (`HoneyTabStrip`, `HoneySegmentedPicker`).
2. **Unsaved dot and close button.** A tab with unsaved changes shows an amber dot. On hover the dot becomes the close button.
3. **The Save button** (`HoneyTaskButton`, `HoneyTaskState.Look`):

   | State | Look |
   |---|---|
   | Nothing to save | A 30 pt `chrome` glass circle with only the icon. It still works: in an untitled document it opens the Save panel |
   | Unsaved changes | The amber "Save" pill. It is the only saturated item in the window |
   | Saving | A circle with a spinner |
   | Saved | A green "Saved" check for 1.5 s, then the circle again |

   - The state comes from `WindowTabs.dirty`, in the same refresh as the dot of the tab.
   - The top row moves with the same spring, so the tab strip uses the space that the circle leaves. With reduced motion there is a quick ease without the spring. With Motion: Off the change is immediate.
   - VoiceOver always reads "Save", with the value "No unsaved changes", "Unsaved changes", "Saving" or "Saved". The tooltip is "Save (⌘S)".
4. **Press squish** (`HoneyGlassButtonStyle`): a pressed button has 0.96 scale and tighter corners.
5. **Pop in** (`AnyTransition.honeyPop`) for toasts and popovers.
6. **A file arrives in the content, not with a window.** A new tab grows into the strip and the pill slides to it. The text and the line numbers fade in and rise 4 pt over `Honey.medium`. The paper, the bars and the window do not move. The fade is on the editor's own layer (`TabEditorSlot.arrive`), so the text accepts clicks and drops during the fade. With reduced motion the text only fades (`Honey.quick`). With Motion: Off it appears immediately.

### Typing animations

Settings ▸ Typing animations controls them. They are on by default. They never touch the text layout, so typing and scrolling stay fast.

- **Caret:** a 2 pt bar in `caret` with a soft `focus` glow. It glides between positions in 90 ms. It does not blink: its opacity goes from 1 to 0.25 and back in a 1.1 s cycle.
- **Current line:** the highlight moves to the new line in 160 ms.
- **More carets** (`CaretLayers`): the same bar without the glow, in step with the first caret. A new caret glides in from the caret that it came from. A removed caret fades in `Honey.quick`. The line of each extra caret has the `current-line` band at 60%, and its line number is `accent-ink`.
- **Matching bracket:** one pulse of 0.5 s (`accent-soft` fill, `accent` outline) when the caret is next to a bracket.
- **Syntax colors:** a 120 ms crossfade when visible colors change.

`EditorAnimation.resolve` gives one of three modes:

| Mode | When | Effect |
|---|---|---|
| `full` | Default | All animations |
| `fades` | Reduce Motion, or Motion: Reduced | Only fades. Nothing glides or scales |
| `none` | Motion: Off, or typing animations off | The system caret and no layers |

## 7. Using the kit

```swift
WindowGroup {
    ContentView()
        .honeyCanvas()
        .honeyRoot(appearance)   // theme, motion, Nunito, amber tint
}
.windowStyle(.hiddenTitleBar)
```

Call `Honey.registerFonts()` one time at launch.

### The status bar

`EditorStatusBar` is a 28 pt `chrome` glass capsule, 8 pt above the bottom of the editor panel. Its parts are `HoneyStatusBar`, `HoneyStatusMenu`, `HoneyStatusButton` and `HoneyStatusItem`. The editor keeps a 44 pt inset below the last line, so the end of a file can scroll clear of the bar.

- **Items, in order:** language (opens the language picker), position (opens Go to Line), indentation, encoding and line endings (menus).
- **Narrow panels:** the indentation goes first, then the encoding and the line endings, then the language.
- For local Python files, the LSP menu follows the position and any multi-line count. It shows "LSP" before launch, "LSP…" during startup, the diagnostic count while connected and "LSP !" on failure.
- Start and Stop Project Server apply to the whole project. Each tab shows only its own diagnostics.
- The Environment & Packages sheet shows the project path and the selected virtual environment. A Honey search field filters the list of packages. Each row has a package name and a right-aligned version in monospace.
- The Python editor underlines errors with a solid `danger` stroke and other diagnostics with a dashed `accent-ink` stroke. The stroke has the width of the caret. Underlines leave the text and selection colors intact. Hovering anywhere on the marked text for `Honey.quick` (140 ms) shows a tooltip in 17 pt Nunito at the default text scale. It wraps at 480 pt and appears below the line or above it when there is too little room. The tooltip keeps clicks in the editor.
- **Multi-line editing** adds an item after the position, in all widths: "Multi-line · 4 lines", as an `accent-soft` pill. A click goes back to one caret.
- **Viewers:** for a file in a viewer, the bar shows only what the file is ("PNG · 1920 × 1080 · 100% · 2.4 MB"). In the hex view it shows the offset (opens Go to Offset), "Read-only" or "Overwrite", and the size. For a large file it shows the position, "Read-only", the size and the progress of the line count.
- **A CSV table** has the language, the separator (a menu) and the number of rows with the `tablecells` symbol. The separator goes first in narrow panels. While a filter is on, the rows are "499 of 1,204 rows", and an `accent-soft` pill after them has Clear Filters.
- **A file on a host that Kiri follows** shows "Read-only · Last 10 MB of 3.7 GB · Following". An `accent-soft` pill after it has the action: Load Whole File, Cancel or Try Again.
- **Items that you can press** show a `surface-2` capsule, 24 pt high, on hover and on keyboard focus. With a solid bar the capsule is `surface-3`. The keyboard also gets the 2 pt `focus` ring. Menus and the language show a small chevron. The space for the chevron is always there, so the bar keeps its width. The language is an `accent-soft` pill with `accent-ink` text.
- **A steady width:** the position keeps space for the widest text that the document can show, at least "Ln 88, Sel 888", with tabular digits. The length of a selection replaces the column ("Ln 12, Sel 5"). The indentation keeps space for "Spaces: 8".
- **Changes animate:** an item that comes or goes scales (from 90%) and fades, and the capsule changes its width with the spring. A number rolls its digits to the new value. Other values fade. With reduced motion there are only fades. With Motion: Off the change is immediate.
- **Rest:** while the user types or scrolls, the bar fades to `Honey.restOpacity` (35%) over `Honey.medium`. The glass becomes 35% of its solid fill with a hairline, so the text below is not blurred. The bar returns over `Honey.quick` in these cases:
  - one second after the last key or scroll;
  - the pointer is within 40 pt;
  - an item gets the keyboard;
  - a menu opens.

  The bar accepts clicks all the time. It stays solid with reduced motion and with Increase Contrast.
- **VoiceOver:** "Language" with the value "Swift"; "Encoding, UTF-8"; "Line endings, LF"; "Go to Line" with the value "Line 12 of 340, column 5"; "Indentation, Spaces: 4".

### The folder sidebar

A folder window shows its tree in a `chrome` glass panel beside the editor (`FolderSidebar`). All tabs of the window share it (`FolderSession`).

**The preview tab**

- A click on a file, or Space, shows the file in the preview tab of the window. The next file replaces the document in that tab (`DocumentWindow.show`). No tab opens or closes. Only the title changes, in the same turn as the text.
- An empty untitled tab is replaced in the same way. If there is no such tab, the preview opens after the current tab. A file that is open already is selected.
- **The title is slanted** (`Font.honeyOblique`), in the tab and in the overflow menu ("name (preview)"). VoiceOver reads the value "Preview" and has the action Keep Open. The row of the file has the action Open in a Tab.
- **These actions keep the tab:** an edit, a save, a double-click on the row or the tab, Return on the row (the keyboard then goes to the editor), and opening the file by name (⌘O, Open Recent, `kiri`, a drop).

**The keyboard**

- The panel has no outline of its own. When the sidebar has the keyboard, the current row has a `surface-2` capsule with the 2 pt `focus` ring. This shows only in the key window. In all other cases the row of the current file has an `accent-soft` capsule.
- A folder window that opens with a file gives the keyboard to the editor. A folder window without a file gives it to the first row of the sidebar.

**Find in the sidebar** (`SidebarFind`, `SidebarSearch`)

- When the sidebar has the keyboard, ⌘F, ⌘G and ⇧⌘G belong to the sidebar. Find and Replace, and Use Selection for Find, always belong to the editor.
- **The field** opens above the rows, 26 pt high: `surface` at 70%, `small` radius, a `line` hairline, and the 2 pt `focus` ring. It has the symbol `magnifyingglass` and the text "Find in folder". The count at its end has a fixed width ("2 of 5", or "No matches" in `danger`). It pops in, or fades with Reduce Motion.
- The field shows the last query of the sidebar, selected. This query is separate from the find bar and from the find pasteboard.
- **A match** is a file or folder whose own name contains the query. Letter case and accents do not matter. Kiri looks in the whole folder, also in closed folders. Matches follow the order of the sidebar and start again at the end.
- Typing goes to the first match at or after the row where the find started. ⌘G or ↓ goes to the next match, and ⇧⌘G or ↑ to the previous one. Kiri opens the folders above the match and scrolls to it. The row has the ring of the keyboard.
- Return closes the field and leaves the keyboard on the row. Escape closes it and goes back to the first row. If the keyboard leaves the field, the field closes.
- With the field closed, ⌘G and ⇧⌘G repeat the last query.
- Nothing beeps. VoiceOver reads the count when it changes.

**Icons** (`FileIcon`)

- A folder is `folder.fill` in `accent-ink`.
- The shape of a file icon shows its kind: `</>` for code and markup, `{}` for data, a gear for settings, a terminal for scripts, a table, a database, or a text document.
- The color shows the language, with a syntax token:

  | Token | Languages |
  |---|---|
  | `syn-number` | Swift |
  | `syn-attribute` | JavaScript, JSON |
  | `syn-function` | TypeScript, Go, Markdown |
  | `syn-string` | Python, shell |
  | `syn-property` | Rust, YAML, TOML, INI |
  | `syn-tag` | HTML, XML, Ruby, Java |
  | `syn-type` | Kotlin, C#, CSS |
  | `syn-keyword` | The C family |
  | `syn-escape` | SQL |

- Plain text and unknown files have `doc.text` in `fg-muted`. No file is amber. The language comes only from the file name.
- `FileIconTests` checks that each color has a contrast of 3:1 on `surface-2`, `canvas`, `surface` and `accent-soft`, in all themes and modes.

**What a row shows**

| State | Look |
|---|---|
| Not open | Nunito 600, `fg` at 85% |
| Open in a tab | Nunito 700, full `fg` |
| In the preview tab | The same, slanted |
| Unsaved changes | A 7 pt `accent` dot at the end |
| The file that the window shows | An `accent-soft` capsule |
| Differs from the last commit | The name in the color of its git mark, and a letter at the end (12 pt, 700) |
| A folder that contains such files | The same color, and a 7 pt ring at the end |

The marks come from the items of the tab strip (`WindowTabs.openFiles`), so they change together with the tabs. VoiceOver reads "Open", "Open, edited" or "Preview", and the current file as selected.

**Git marks** (`GitStatus.Mark`, `FolderGit`)

| Mark | Color | Letter |
|---|---|---|
| Changed | `accent-ink` | M |
| Added | `ok` | A |
| Untracked | `ok` | U |
| Conflict | `danger` | ! |

- The colors are those of the marks in the gutter. For the small text of a row, each color has 15% of `fg` in it (`Mark.ink`). `GitStatusTests` checks a contrast of 4.5:1 on `surface-2`, `canvas`, `surface` and `accent-soft`, and 7:1 with high contrast, in all themes.
- The letter shows the mark without the color. In Matcha, `accent-ink` and `ok` are both green.
- The mark of a folder is a ring and not a dot, because a dot means unsaved changes.
- A mark that comes, goes or changes fades in `Honey.quick`.
- VoiceOver reads "modified", "added", "untracked" or "conflict" after the state of the tab, and for a folder "contains changes". The help tag of the row shows the same words below the path.

**Context menus** (`SidebarMenu`) are system menus:

- **File:** Open to the Side, Open in New Window; Reveal in Finder, Copy Path, Copy Relative Path; Rename….
- **Folder:** New File…; Open in New Window; Reveal in Finder, Copy Path, Copy Relative Path.
- **Header and empty area** (the folder of the window): New File…; Reveal in Finder, Copy Path.
- Rename… and New File… are off in a folder that is not writable. There is no Move to Trash.
- Open in New Window gives a file its own window without a sidebar. If a tab shows the file, the tab moves. A folder gets a folder window.

**Names** (`NameField`)

- Rename… changes the name in the row into a field, with the name selected. New File… opens the folder and puts an empty row at its top. For the folder of the window, the row is above the list.
- The field is `surface` with the `small` radius and the 2 pt `focus` ring. Return accepts the name. Escape, or a loss of the keyboard, cancels.
- Kiri refuses a name that is empty, that exists, or that contains `/` or `:`. The ring becomes `danger`, and the reason shows below the field in `danger`, 12 pt. VoiceOver reads the reason. Kiri never overwrites a file.
- A new file opens in a tab with the keyboard in its editor. The document of a renamed file moves with it, so its tab and its unsaved changes stay.

**Width** (`SidebarLayout`, `SidebarEdge`)

- The default is 230 pt. The limits are 180 and 400 pt. All folder windows use the same width (`Prefs.sidebarWidthKey`).
- The edge is the 10 pt of canvas between the panels. Over it, the pointer is the column-resize cursor, and a 4 × 36 pt `fg-muted` grip fades in. A double-click springs back to the default.
- In a narrow window the sidebar becomes narrower, down to 180 pt, so that the editor keeps 220 pt. The narrowest window is 480 pt.

**VoiceOver**

- The panel is "Files in tidepool". Each row is a button. A folder is "Sources, folder" with the value "collapsed" or "expanded". A row in a folder adds its depth ("level 2").
- This is not an outline. SwiftUI gives custom rows no outline role, so the outline commands of VoiceOver do not work here.
- The edge is a slider, "Sidebar width, 230 points", with steps of 10 pt and the action Default Width.

**Other bars:** an open find bar stays when the file changes, and searches the new file. The command palette closes.

### Settings

Settings (⌘,) is one window. Its size follows its content, up to the height of a 13" screen. A taller panel scrolls.

- The title is on the canvas beside the traffic lights. A segmented picker is centered below it: General (⌘1) and Shortcuts (⌘2). ⌃⇥ also changes the pane.
- Both panes stay in the layout, so the window does not jump. The hidden pane has no opacity, and the pointer, the keyboard and VoiceOver cannot reach it. A change crossfades over `Honey.quick`, and the new pane rises 6 pt. With reduced motion it only fades.
- General is one 600 pt panel. Its groups have section labels (§4) and a `line` hairline between them. A row has a bold title, a `fg-muted` caption, and the control at the end.

| Group | Rows |
|---|---|
| Appearance | Theme (the swatches), Light or dark (System, Light, Dark) |
| Editor | Font, with a sample line; Text size (− 100% +); Wrap lines; Indentation (Tabs, 2, 4 or 8 spaces); Reopen at launch; Reopen subfolders |
| Motion | Motion (System, Full, Reduced, Off); Typing animations |
| Updates | Check automatically, with Check Now and the version; What's new |
| Privacy | Crash reports; Usage analytics; Pictures from elsewhere in previews (Ask, Always Deny, Always Allow); a link to what Kiri collects; Send Feedback… |
| Command line tool | The state of the `kiri` command and its path, or Install… |

- **Font menu:** System (SF Mono) first, then the installed monospaced families, each in its own font. The sample line is on a `current-line` well with a `line` hairline, in the selected font, the editor's size and the syntax colors.
- No control shows a focus ring when the window opens.

**Theme swatches** (`ThemePicker`, `ThemeSwatchArt`)

- Six swatches, 60 pt high, share the width of the panel. Each uses the colors of its own theme: a band of accent, the canvas, and a corner of paper with three lines of code.
- The light version is above the diagonal and the dark version below it. With Increase Contrast both use their high-contrast values.
- The name is below the swatch, 12 pt, 600 `fg-muted`. The selected theme has an 800 `fg` name and a 2.5 pt `focus` ring, 4 pt outside the swatch.
- The swatch under the pointer or the keyboard grows 4% and has a 2 pt muted ring. ← and → move between swatches.
- **To try a theme:** put the pointer or the keyboard on a swatch. All windows show the theme with the crossfade (`ThemePreview`, only in memory). The selected theme returns when the pointer leaves, when the window goes to the back, or when it closes. A click, Space or VoiceOver's press keeps the theme (`ThemePreview.keep`).

### Settings ▸ Shortcuts

This pane lists all commands of Kiri's menus (`ShortcutCommand`) with their keys, also commands without a key. It is one 600 pt panel, as tall as General.

`ShortcutStore` keeps only the changes (`keyboardShortcuts` in the preferences). The menus, the palette, the help window and the tooltips read the keys from it. A key that the user sets is the key on this keyboard. macOS can move Kiri's own keys on other layouts.

- **The head** has three items:
  - The search field, "Search commands or keys". Each word can match the name, the menu, extra words or the key ("⌘K" or "command k"). It gets the keyboard when the pane opens.
  - A "2 Conflicts" glass button when two commands share a key. It shows only those commands. "Show All" goes back.
  - Reset All…, which asks first. It is off when nothing is changed.
- **The list** has a section for each menu, and then **Fixed**: the keys of macOS and Kiri's keys outside its menus (⌘1–⌘9, ⌃⇥, ⌥↩), muted.
- **A row** has the name in Nunito 600 and the key caps at the end. During a search the menu shows below the name.
  - A changed key is `accent-soft` with a 1.5 pt `accent` outline and `accent-ink` text, and has a reset arrow.
  - A command without a key has a dashed "Add" cap.
  - A shared key shows "Same key as Find Next" with a triangle, in `danger`, on both rows.
- **Keyboard:** ↑ and ↓ select a row (`accent-soft` fill) and Return records a key. With Keyboard Navigation on, Tab reaches each key and reset button. Escape clears the search, and then closes the window.
- **Recording:**
  - The cap becomes a 120 pt paper well. Its 2 pt `focus` ring breathes (opacity 1 to 0.45, 1.1 s, also with reduced motion). It shows the modifiers that are down ("⌥⌘…").
  - A line below the row has small buttons that are also keys: ⌫ None, ↩ Default (only for a changed key), ⎋ Cancel.
  - The recording gets each key press, also ⌘Q and ⌘W. Tab, or a click in another place, ends it.
  - Kiri refuses a key that types text, a key that macOS keeps (⌘Space, ⌘Tab, screenshots, ⌃F2), and a fixed key. The reason shows in `danger`, and the cap shakes for 0.32 s (not with reduced motion). The recording continues.
  - For a key of another command, or a key that text views use (⌃A, ⌘←), Kiri asks in `accent-ink`. Return or Use It confirms.
  - The new key pops in with the spring, and the row glows in `accent-soft` for 0.7 s. With reduced motion there is only the glow. With Motion: Off there is nothing.
- **VoiceOver** reads each step. The key is a button, "Shortcut for Save", with its key as the value.
- The footer says that System Settings ▸ Keyboard ▸ App Shortcuts has priority.

### First-run hint

An empty untitled document shows `StartHint` in the center of its paper, above the status bar and behind the find bar. Its lines are 28 pt high and 216 pt wide, 13 pt Nunito 600 in `fg-muted`, with key caps at the end:

1. Open a file (⌘O)
2. Open a folder (⇧⌘O)
3. Everything else (⌘K)
4. Install the kiri command, in `accent-ink` and without a key, until the command is installed
5. A "Recent" section label with the five most recent files and folders, each with a symbol. Long names become shorter in the middle

- Each line is a button. On hover it has a `surface-2` fill with the `small` radius and `fg` text. The link gets an underline. The keyboard gets the `focus` ring.
- The hint never takes the keyboard. The caret is on line 1, and typing starts the document.
- The hint fades over `Honey.quick` with the first character. It does not return in that document, also not after undo. It hides while the palette is open.
- A document with a file never shows it. If the panel is too small, the recent items go first, and then the whole hint. Lines are never cut.
- **What's new** (`WhatsNewNotice`) uses the same place and style after an update. Over a document with text, it has its own panel.
- **The question for feedback** (`FeedbackAskNotice`) shows one time, in the place and style of What's new, up to 300 pt wide. It has the question in the headline, one muted sentence, and two lines: "Answer…" in `accent-ink`, and "Not now" with the Escape key cap. It never takes the keyboard. If the panel is too low, the sentence goes first.

### Send Feedback

`FeedbackWindow` is 540 pt wide on the canvas, with a hidden title bar.

- The title and the sentence below it depend on what opened the window: the Help menu, a crash, or the question for feedback.
- The text and the email address are paper wells with the `control` radius and a 2 pt `focus` ring. The email address is one line, and it is optional.
- The caption with the lock says what Kiri sends. It says "Sent anonymously" only while the email field is empty.

### Bars over the editor: find, the command palette and the language picker

These bars are `chrome` glass with the `control` radius, 12 pt below the top of the editor panel. Only one is open at a time.

They never move the text down. The editor scrolls so that the target is in the free area, below the bar and above the status capsule. At the head of a file, line 1 shows completely, 8 pt below the bar. The bar never cuts the first line.

- **Find bar** (`FindBar`, ⌘F):
  - The find field contains the count ("3 of 12", "12 matches", "No matches", "Invalid pattern") in a fixed width.
  - Then follow match case, regular expression, previous, next and close. A chevron at the start opens the replace row.
  - The fields are paper wells with a `line` hairline, and a 2 pt `focus` ring for the keyboard.
- **Buttons in a bar** have no glass. They are 26 pt with the `small` radius, and a faint `fg` fill on hover and press. A toggle that is on is an `accent-soft` pill with an `accent` outline and `accent-ink` text.
- **Matches in the text** are layers below the glyphs, never text attributes. Each match is `accent-soft`. The current match is `selection` with a 1.5 pt `accent` outline. While the keyboard is in the bar, the current match is not selected, so it never shows the grey of an inactive selection. Escape selects it.
- **Motion:** the bars arrive with `honeyPop`, or fade with Reduce Motion. The replace row opens with the spring. The rows of the palette change immediately.

### The command palette

`PaletteController` drives one field that finds files, tabs and commands (⌘K, ⌘P, and ⌘L with a colon). The panel is glass, up to 520 pt wide, with the 2 pt `focus` ring. It has a 38 pt field, a `line` hairline and a list of up to eight 30 pt rows. More rows scroll. The keyboard stays in the field. Escape, ⌘K or a click in the text closes the palette.

- **A row** has a 16 pt icon, a title in Nunito 600, a muted 12 pt detail, and the key caps of a command.

  | Row | Icon | Detail |
  |---|---|---|
  | File | Its `FileIcon` | Its folder |
  | Tab | `rectangle.stack` | |
  | Command | `command`, a checkmark, or an open circle for one of several choices | Its menu ("View ▸ Theme") |

  One choice of several reads "Theme: Tide". In a narrow panel the folder becomes shorter ("…/Tidepool"), and then the detail goes. The key always stays.
- **The typed letters** are marked with weight and ink: 800 at full `fg`, against 600 at 80% `fg` in the title and 600 `fg-muted` in the detail.
- **The selected row** has an `accent-soft` capsule. The pointer shows a hover fill and selects nothing. A click runs the row. VoiceOver reads the number of results and the selected row.
- **Order without text:** the other tabs, the recent files, then the commands in the order of the menus.
- **Order with text:** the best match first (`FuzzyQuery`). A file or tab comes before a command with the same score. A file that is open shows once, as its tab. If nothing matches, a sentence says so.
- **Commands** come from the menu bar when the palette opens (`MenuCommands`). The palette leaves out Hide, Quit, the window list, recent files, Go to Tab, the items that macOS adds to the Edit menu, and items that are off.
- **To run a command,** the palette closes, gives the keyboard to the editor, and selects the menu item one turn later. Thus Copy, Undo and Make Upper Case act on the document.
- **Go to Line** (`:42` or `:42:7`) shows one line in place of the list: "Go to line 42", what to type, or "Not a line" in `danger`, with "of 340" at the end. The caret goes to the line while you type, and the line pulses once in `accent-soft` (0.7 s). With reduced motion the band stays. Return keeps the position. Escape, or a deleted colon, goes back to the previous selection and scroll position.
- **The language picker** (⌃⌘L) is the same panel with only the languages:
  - The field has a `</>` icon and the text "Search languages by name or file extension".
  - Each row has a `FileIcon` and up to four extensions. The language of the document has an `accent-ink` tick at the end.
  - Without text, Plain Text is first and the others follow by name. With text, a full name, extension or file name comes first ("rs" gives Rust). Then the letters are scored (`LanguageSearch`).
  - The arrows show the language in the document. Return keeps it. Escape restores the previous one. ⌘K changes the panel into the palette.
- **Open Remote** (⌥⌘O) is the same panel with a `network` icon. It lists hosts and recent places, and then the folders and files of the host. The first row of a folder is "Open this folder". Return on a host or a folder goes into it, and the panel stays open.
- **Previews:** the arrows show a theme, an appearance or a language in the app while its row is selected. The first result shows nothing until an arrow is pressed, so that typing "gr" does not turn the windows Graphite. Themes and appearances show in all windows with the crossfade. A language shows after 120 ms. Only Return writes the setting. If the palette closes in another way, or its window goes to the back, the previous choice returns.

### Files on a host

- **The tab** has the name of the host after the title, in the style of a folder name ("hosts · myhost"). A file with sudo adds "sudo".
- **The header of the sidebar** has the name of the host after the name of the folder, and a refresh button.
- **While there is no text,** the paper shows one group in the center (`RemotePanel`): a symbol, a title in Nunito 800, one sentence in `fg-muted`, and one or two buttons. The states are not connected (Connect), connecting (Cancel) and failed (Try Again, Open with sudo). The progress shows only after 0.3 s, so a fast host shows none.
- **A question of ssh** is a sheet (`RemoteQuestionSheet`): a symbol, a title, one sentence, one field and the Remember box. The fingerprint of a new host is monospaced, in a `surface-2` box. Escape cancels. Return connects, but it does not accept the key of a new host.

### Git blame

- **The column** (`BlameGutter`) is left of the line numbers. It shows the author and the email in the size of the gutter, cut to fit. It never uses more than a third of the editor's width. An edited line reads as not committed yet.
- **The card** (`BlameCard`) floats to the right of the column. It appears after the pointer rests for 0.45 s. It is `surface` with a `line` hairline, the `card` radius and a soft shadow, 340 pt wide. It accepts no clicks.
- **Content:** the author and the email, then the date and the hash, a `line` hairline, and the full message.
- **Motion:** the card opens as a box of the header's height. It grows sideways from the avatar, and then down. With reduced motion it fades. With Motion: Off it appears immediately.
- **VoiceOver** reads the commit of the caret's line as the value of the column.

### Git changes

The marks are 3 pt wide, at the right edge of the line-number gutter. The shape and the color differ, so color is not the only sign:

| Change | Color | Shape |
|---|---|---|
| Added | `ok` | A solid bar |
| Changed | `accent-ink` | A bar with round ends and a gap at each end |
| Deleted | `danger` | A wedge between two lines |

**The peek** (`ChangePeek`) is a card below the change, over the text. It has the `card` radius, a 3 pt strip in the color of the change on its left edge, the committed lines, Revert, and buttons for the previous change, the next change and close. It moves with the text. Escape, an edit or the close button closes it.

### Git branch

`BranchLabel` is in the top row, before the buttons on the right. It has no glass, because it is not a button. A drag on it moves the window.

- **Content:** the symbol `arrow.triangle.branch` and the name, 13 pt, Nunito 600, in `fg-muted`. A name has at most 28 characters and loses its middle.
- **Uncommitted changes:** a 7 pt `accent-ink` dot after the name. Without changes there is no dot, so color is not the only sign. The dot scales in and out with `Honey.shape`. With reduced motion it fades.
- **Narrow windows:** below 760 pt for the row, only the symbol and the dot stay.
- **The tooltip** has the full name, and "Uncommitted changes" or "No uncommitted changes". VoiceOver reads "Git branch" with the value "main, uncommitted changes".

### Markdown preview

- The page has a transparent background, so the paper of the editor panel shows through. Its colors are the tokens of the theme.
- Text is Nunito, 15 pt at 100%. The text size of the editor scales it. The column has a maximum width of 50 rem.
- Code blocks use the syntax tokens and have a Copy button.
- The notice about external pictures is at the top of the preview.
- Mermaid diagrams use the colors of the theme. Their zoom buttons show when the pointer is on the diagram.

### Calendars, mails and RTF

- A calendar and the head of a mail use the page of the Markdown preview: the tokens of the theme and Nunito.
- **The message of a mail in HTML** is a white card in all themes (`.mail-html`), because mails set their own colors for a white page.
- **RTF** keeps its own fonts. In dark mode, `NSTextView` changes its colors so that black text is light.

### CSV table

`TableView` takes the place of the text on the same paper. It draws its cells itself.

- **Cells** use the font of the editor in `fg`. Rows are 28 pt high at 100%. All sizes follow the text size of the editor.
- **Header:** Nunito Bold on `current-line`, in the height of its text plus 12 pt. It stays at the top. On hover a column is `surface-2`, and pressed it is `surface-3`.
- **Lines** between rows, columns and the header are one pixel in `line`. The line numbers have no lines and no background.
- **Line numbers** use the gutter font in `gutter`, on the baseline of the cells. The number of a selected row is `fg`.
- **Sort:** the sorted column has its name in `accent-ink`, and an arrow (up or down) before a right-aligned name or after a left-aligned one. The arrow shows the state, not the color alone. A click changes the rows immediately, with no animation.
- **Filter button:** 18 pt square with a 5 pt corner radius, 6 pt from the right edge of the header, with three lines that become shorter. At rest it has only the lines, in `muted`. On hover and with its panel open it has a `surface-3` background and the lines in `fg`. While the column is filtered it is a solid `accent` shape with the lines in `accent-fg`. Thus the shape shows the state, not the color alone. The keyboard also gets the `focus` ring.
- **Filter panel:** a card 268 pt wide on `surface`, with the `card` radius, a `line` border and a small shadow. Its right edge is at the button, and it stays 8 pt inside the table. It has the two sorts, the condition and the values, with a `line` between them. Rows are 26 pt high, and the list shows at most 9. The panel ends above the status bar. In a low window the list becomes shorter first, and then the content of the card scrolls. The panel fades in and moves down 4 pt over `Honey.quick`. With reduced motion it only fades. With Motion: Off it shows immediately.
- **No rows:** "No rows match the filters" and a Clear Filters button, in the center of the table.
- **Selection:** the row is `selection` with the keyboard, and `accent-soft` without it.
- **Alignment:** a column with only numbers aligns right, and its header does too. All others align left. The space on each side of the text is 10 pt.
- **Width:** 44 to 360 pt from the content. A drag on the edge of a header can make it wider.
- **Notice** (a quote that never closes, too many columns): a bar at the top on `accent-soft`, in the look of the notice about external pictures, without buttons.
- **VoiceOver:** a column header is a button with its name and "Sorted ascending", "Sorted descending" or "Not sorted", and "filtered" while it has a filter. Its filter button is "Filter by City" with "Filtered" or "Not filtered". After a change of the filters VoiceOver reads the number of rows. A row reads its line and its cells with the names of the columns.

### Viewers

- A viewer takes the place of the editor on the same paper. The window, the tabs and the status bar do not change.
- A picture opens at its actual size, or smaller to fit.
- If macOS does not show all of a document, a notice is at the top of the panel (`PanelNotice`). It has the look of the notice about external pictures, with a triangle and "Open in …". It stays, because the user cannot see what is missing.
- A document of Office or iWork has the pages of Quick Look, white in all themes. A file that cannot show has a message in the center: a symbol, a title, one sentence, and "Open in …".
- The hex view draws its rows itself, in the font of the editor: the offset in `gutter`, 16 bytes in groups, and the same bytes as text. Narrow panels show fewer bytes in a row. The column with the keyboard has the caret, and the other column shows the same byte with an outline in `accent`. Changed bytes have a mark. Nothing animates.
- A program has a header (type, processor, libraries, filter) above a table with four columns. The names use the monospaced font. The other columns are Nunito in `muted`.
- MIDI, fonts and certificates are one column of text in the center: a title in Nunito Bold, a line in `muted`, and rows of a name and a value with a `line` below each (`FactsTable`). Section labels are `honeySectionLabel`.
- The characters of a font are in cells of 52 pt at 100%. The selected cell has an `accent` background at 28%.
- An archive is a tree with the rows and icons of the folder sidebar, and the unpacked size at the end. ⌥-click opens or closes all folders in a folder.

### PDFs

`PDFViewer` shows the pages one below the other on the paper (`surface`). The pages are white in all themes. Things that Kiri draws on them use the light colors of the theme.

- **Width:** the widest page is as wide as the panel minus 20 pt on each side, and at most four times its actual size. This stays when the panel changes its size, until the user zooms. A double-click beside the text restores it. The last page scrolls 48 pt clear of the bottom, above the status bar.
- **Status bar:** "PDF · Page 3 of 12 · 4 annotations · 2.4 MB". Its width does not change with the page. Without annotations, it does not mention them.
- **Matches of find** use `accent-soft`. The current match uses `selection` with an `accent` outline, 1.5 pt at all zoom levels. The colors multiply into the page, so the words stay dark. The find bar has one more toggle, whole words, and a lock, because nothing in the text can be replaced. "No text to find" is in `fg-muted`, because it is not an error.
- **Annotation bar** (`AnnotateBar`): a [bar over the editor](#bars-over-the-editor-find-the-command-palette-and-the-language-picker). Its button in the top bar is `pencil.tip.crop.circle`, filled while the bar is open.
  - One row: the tools, the five colors, the text size (smaller, the number, larger) for a text box, the three widths for the pen, a trash button while an annotation is selected, and close. In a narrow panel there are two rows.
  - A color is a 14 pt dot in its `fill` for a highlight, in its `ink` for a line, and in its `text` for a text box. The current color has the pill of a toggle that is on.
  - For a PDF that Kiri does not annotate, the bar shows a small `lock`, the reason in one or two sentences, and "Annotate a Copy" for a signed PDF. It uses no alert and no `danger`, because nothing is wrong.
- **A selected annotation** has a 2 pt `focus` outline, 4 pt outside it, for each line. The width is the same at all zoom levels. A text box has a round 9 pt handle, white with a `focus` outline, on its left and right side.
- **A note** is a sheet of paper with a folded corner, 24 pt of the page. A mark that has a note shows the same sheet at 10 pt, at the end of its last line.
- **The card of a note** (`NoteCard`) looks as the card of git blame: `surface`, a `line` hairline and the `card` radius. It is 280 pt wide and stays in the panel, next to the note. From top to bottom: the author if the note has one, the text, the replies, and the reason in `fg-muted` if the text cannot change. The text scrolls when it is long. "Write a note" shows while it is empty.
- **A text box** is text without paper or border, 3 pt inside its outline. While the user types, the text view is exactly over its place, with the same outline and no handles.
- **Tools that place something** (Note and Text Box) show a crosshair and turn off after one. A click that closes a card or ends typing does nothing else.
- **The pen** (`pencil.tip`) shows a crosshair and stays on. A line shows while it is drawn, in its final color and width, and does not change at the end. The widths are 1.5, 3 and 6 pt of the page. Each button shows a line of its width, and has a name ("Thin line").
- **A drawing** is selected by a click at most 4 pt of the screen from its line, not by its complete rectangle. The outline goes around the rectangle.
- **Go to Page** uses the design of Go to Line with its own words: "Go to page 5", "of 12", "Not a page".
- **A locked file** shows, in the center of the paper: the symbol `lock.doc`, "This PDF is locked", a line that says that Kiri does not keep the password, and one row with the password field and a glass Open button. The field is 32 pt high: `surface`, `small` radius, a `line` hairline and the 2 pt `focus` ring. A wrong password empties the field and shows a message below it, in `danger` with a symbol. The space for the message is always there, so nothing moves.
- **Motion:** the annotation bar arrives as the find bar does. A mark, a note, a text box and a line show immediately. The note card fades in (`quick`), and text can be typed from the first moment. It does not fade if Motion is Off. Find and Go to Page go to their page immediately.

### Zoom

- A zoom follows the fingers and has no animation of its own. A picture zooms around the pointer.
- When a text zoom ends, the size becomes a full percent. Within 4% of 100% it becomes 100% (`TextZoomScale`).

### Disk image

This is the first part of Kiri that a user sees. It has warm paper and one clear action.

![The disk image window](screenshots/07-dmg.png)

- **Window:** 660 × 392 pt of content, plus the 32 pt title bar of Finder. There is no toolbar, sidebar or status bar. Icons are 128 pt with 13 pt labels. Kiri is at (170, 204) and Applications at (490, 204). The volume has Kiri's icon.
- **Picture:** `scripts/dmg/dmg-background.mjs` draws `background.svg`, `background.png` and `background@2x.png`. dmgbuild combines the two PNG files into one HiDPI TIFF. The picture is `canvas` paper with light from the top left, a soft `accent-soft` tone at the bottom right, a faint honeycomb in two corners and some honey hexagons.
- **Text:** "Kiri is almost home" (Nunito 800, 25 pt, `fg`), and below it "Drag it into Applications and you’re all set." (600, 14 pt, `fg-muted`).
- **Icons** are on two frosted glass cushions (168 pt, 44 pt radius). Each label is on a soft honey tag.
- **The cue:** a dotted `accent` trail goes from Kiri to Applications and ends in a smiling bee.
- **Bottom line:** "Then open Kiri and press ⌘K to find anything" (600, 12 pt, `fg-muted`, with the key in `accent-ink`).
- Finder draws the labels in black over a background picture, in light and in dark mode. Thus one picture works for both.
- If you change the geometry, change `dmg-background.mjs` and `scripts/dmg/settings.py` together.
