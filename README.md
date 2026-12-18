<p align="center">
  <strong>English</strong> | <a href="README.zh-CN.md">简体中文</a> | <a href="README.zh-TW.md">繁體中文</a> | <a href="README.ja.md">日本語</a> | <a href="README.ko.md">한국어</a> | <a href="README.fr.md">Français</a> | <a href="README.de.md">Deutsch</a> | <a href="README.es.md">Español</a> | <a href="README.ru.md">Русский</a> | <a href="README.pt.md">Português</a> | <a href="README.id.md">Bahasa Indonesia</a> | <a href="README.it.md">Italiano</a> | <a href="README.tr.md">Türkçe</a> | <a href="README.vi.md">Tiếng Việt</a> | <a href="README.th.md">ไทย</a> | <a href="README.pl.md">Polski</a> | <a href="README.nl.md">Nederlands</a>
</p>

# Kumu

**Copy Once, Paste Anytime.**  
*The clipboard manager macOS was missing.*

Kumu is a native, privacy-first clipboard manager for macOS built with SwiftUI, SwiftData, and AppKit. Every copy becomes part of a clean, searchable library of cards—so you can retrieve text, links, images, files, videos, rich text, and colors without breaking your flow.

[Download for Mac](https://github.com/qier222/Kumu/releases/latest)

![Kumu clipboard manager interface showing saved text, images, links, colors, and prompts](docs/images/kumu-hero.png)

## Features

- **Multi-Type Cards**: Automatically organizes plain text, rich text (RTF/HTML), links with rich previews, images, files, videos (with thumbnail generation), and color values into clean cards.
- **Collections**: Group frequently used snippets, prompts, links, and project fragments into custom Collections. Clearing History leaves items in Collections untouched.
- **Keyboard-First Workflow**: Summon Kumu anywhere with a global shortcut (`⌘⇧V`), search instantly, navigate with the keyboard, preview with Spacebar, paste directly, or paste as plain text.
- **Built-In Screen Color Picker**: Sample any color directly from your screen, save it to your history, and copy it in your preferred format (HEX, RGB, HSL, CMYK, and more).
- **Private by Design**: All clipboard history and media stay strictly local on your Mac. Configure history retention limits and ignore sensitive apps such as password managers.
- **Native macOS Experience**: Lightweight menu bar app with dockable horizontal or vertical panel layouts, Universal Clipboard support, and Sparkle auto-updates for direct builds.

## Requirements

- **macOS 26.0** or later
- For building from source:
  - **Xcode** (with macOS 26 SDK)
  - **[Tuist](https://tuist.io/)** (manages `Project.swift` and workspace generation)
  - **[mise](https://mise.jdx.dev/)** *(optional, for task shortcuts in `mise.toml`)*

## Building from Source

### Using `mise` (recommended)

```bash
git clone https://github.com/qier222/Kumu.git
cd Kumu
mise trust
mise run dev
```

Other available tasks:

```bash
mise run generate   # Generate Kumu.xcworkspace via Tuist
mise run build      # Build the Debug configuration
mise run release    # Build the Release configuration
mise run test       # Run the unit test suite
```

### Using Tuist & Xcode directly

```bash
tuist install
tuist generate --no-open
open Kumu.xcworkspace
```

### Code Signing for Local Builds

No personal Apple Development Team ID is hardcoded in this repository. To build and run locally:

1. Either select your own **Team** in Xcode's **Signing & Capabilities** tab, or
2. Copy [`Configs/Signing.local.xcconfig.example`](Configs/Signing.local.xcconfig.example) to `Configs/Signing.local.xcconfig` (gitignored) and set `DEVELOPMENT_TEAM = <YOUR_TEAM_ID>`.

## Project Structure

```text
Kumu/
├── Configs/          # Build & version xcconfig files
├── Kumu/
│   ├── Sources/
│   │   ├── Models/   # SwiftData models and persistence configuration
│   │   ├── Services/ # Clipboard monitor, storage, paste, shortcuts, updates
│   │   ├── Storage/  # File storage and UserDefaults keys
│   │   ├── Views/    # Main panel, cards, preferences, debug views
│   │   └── Utils/    # Constants, localization, color & link utilities
│   ├── Resources/    # Assets, sounds, sprites, bundled minimal FFmpeg
│   └── Tests/        # Unit tests
├── Tuist/            # Swift Package dependencies (Package.swift)
├── docs/             # Release documentation and README assets
├── scripts/          # Build, test, FFmpeg, and Sparkle release scripts
└── Project.swift     # Tuist project manifest
```

## Third-Party Notices

Kumu bundles a minimal LGPL build of **FFmpeg** (with statically linked **libdav1d**) to extract metadata and thumbnails from video formats not natively supported by AVFoundation (`mkv`, `webm`, `flv`, `avi`), and uses several open-source Swift packages.

See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and [Kumu/Resources/FFmpeg/FFmpeg-README.md](Kumu/Resources/FFmpeg/FFmpeg-README.md) for full details and rebuild instructions.

## License

Kumu is licensed under the **GNU General Public License v3.0 (GPL-3.0)**. See [LICENSE](LICENSE) for the full license text.
