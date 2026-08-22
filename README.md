# PastePal

A lightweight, native macOS clipboard history manager that lives in your menu bar. Everything you copy (text, images, files) is kept in memory, and a global hotkey brings up a searchable panel to re-paste anything.

Built from scratch with SwiftUI + AppKit. No dependencies, no telemetry, no accounts — your clipboard never leaves your Mac.

## Features

- **Global hotkey** (`⌘⇧V`) opens a floating search panel from anywhere
- **Captures text, images, and file copies** (screenshots, Finder files, etc.)
- **Search/filter** — just start typing
- **Keyboard-first**: `↑`/`↓` to navigate, `⏎` to paste, `esc` to close
- **Privacy-aware**: skips password-manager copies (`org.nspasteboard.ConcealedType` / `TransientType`)
- **Menu bar app** — no dock icon, stays out of the way
- **Launch at login** toggle
- **In-memory only** — history clears when the app quits (no disk traces)
- Holds the last **200 items**, with automatic de-duplication

## Requirements

- macOS 14 (Sonoma) or later
- Xcode 15+ (full Xcode, not just Command Line Tools)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`

## Build

```bash
git clone <your-repo-url>
cd PastePal
xcodegen
open PastePal.xcodeproj
```

Then press `⌘R` in Xcode, or build from the command line:

```bash
xcodebuild -project PastePal.xcodeproj -scheme PastePal -configuration Debug build
```

The built app lands in `~/Library/Developer/Xcode/DerivedData/PastePal-*/Build/Products/Debug/PastePal.app`.

## First-run setup

PastePal needs **Accessibility permission** to paste into other apps (it simulates `⌘V`):

1. On first paste attempt, macOS will prompt you
2. Or go to **System Settings → Privacy & Security → Accessibility** and enable PastePal

The clipboard monitoring itself works without any permissions.

## Usage

| Action | How |
|---|---|
| Open history | `⌘⇧V` anywhere, or click the menu bar icon → "Show Clipboard History" |
| Search | Just type |
| Paste an item | `⏎` or click it |
| Close panel | `esc` or click away |
| Clear history | Menu bar icon → "Clear History" |
| Launch at login | Menu bar icon → "Launch at Login" |

## How it works

- **Monitoring**: macOS has no "clipboard changed" event, so PastePal polls `NSPasteboard.general.changeCount` every 0.5s (this is what every clipboard manager does).
- **Hotkey**: Registered via the Carbon `RegisterEventHotKey` API — works globally without the accessibility API.
- **Pasting**: Writes the selected item back to the pasteboard, then posts a synthetic `⌘V` via `CGEvent` to the previously-focused app.
- **Panel**: A borderless, floating `NSPanel` hosting a SwiftUI view, similar to Spotlight/Raycast.

## Project structure

```
PastePal/
├── project.yml              # XcodeGen project definition
├── Resources/Info.plist
└── Sources/
    ├── PastePalApp.swift        # App entry + AppDelegate (menu bar, paste flow)
    ├── ClipboardMonitor.swift   # NSPasteboard polling
    ├── HistoryStore.swift       # In-memory history with dedupe
    ├── HotkeyManager.swift      # Global ⌘⇧V (Carbon)
    ├── FloatingPanel.swift      # Floating NSPanel + CGEvent paste
    └── PanelView.swift          # SwiftUI search panel
```

## Roadmap / ideas

- [ ] Persist history across restarts (SQLite)
- [ ] Pin favorite items
- [ ] Rich previews (hover to see full image/text)
- [ ] Customizable hotkey
- [ ] App icon
- [ ] Per-app ignore list

## License

MIT — do whatever you want with it.
