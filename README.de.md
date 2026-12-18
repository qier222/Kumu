<p align="center">
  <a href="README.md">English</a> | <a href="README.zh-CN.md">简体中文</a> | <a href="README.zh-TW.md">繁體中文</a> | <a href="README.ja.md">日本語</a> | <a href="README.ko.md">한국어</a> | <a href="README.fr.md">Français</a> | <strong>Deutsch</strong> | <a href="README.es.md">Español</a> | <a href="README.ru.md">Русский</a> | <a href="README.pt.md">Português</a> | <a href="README.id.md">Bahasa Indonesia</a> | <a href="README.it.md">Italiano</a> | <a href="README.tr.md">Türkçe</a> | <a href="README.vi.md">Tiếng Việt</a> | <a href="README.th.md">ไทย</a> | <a href="README.pl.md">Polski</a> | <a href="README.nl.md">Nederlands</a>
</p>

# Kumu

**Einmal kopiert, jederzeit eingefügt.**  
*Der native Zwischenablage-Manager, der macOS gefehlt hat.*

Kumu ist ein nativer, datenschutzfreundlicher Zwischenablage-Manager für macOS, entwickelt mit SwiftUI, SwiftData und AppKit. Jeder kopierte Eintrag landet als übersichtliche, durchsuchbare Karte in deiner Bibliothek – egal ob Text, Link, Bild, Datei, Video, formatierter Text oder Farbwert.

[Für Mac laden](https://github.com/qier222/Kumu/releases/latest)

![Kumu Zwischenablage-Manager mit gespeicherten Text-, Bild-, Link-, Farb- und Prompt-Karten](docs/images/kumu-hero.png)

## Funktionen

- **Vielseitige Karten**: Ordnet Klartext, formatierten Text (RTF/HTML), Links mit Vorschau, Bilder, Dateien, Videos (mit Vorschaubild) und Farbwerte automatisch in klaren Karten.
- **Sammlungen**: Organisiere häufig genutzte Snippets, Prompts, Links und Projektbausteine in eigenen Sammlungen. Beim Leeren des Verlaufs bleiben Sammlungen unberührt.
- **Tastatur-Workflow**: Rufe Kumu überall per Kurzbefehl (`⌘⇧V`) auf, suche sofort, navigiere per Tastatur, nutze die Leertaste für Vorschauen und füge direkt oder als Klartext ein.
- **Integrierte Bildschirmpipette**: Nimm jede Farbe direkt vom Bildschirm auf, speichere sie im Verlauf und kopiere sie im gewünschten Format (HEX, RGB, HSL, CMYK u. v. m.).
- **Datenschutz ab Werk**: Verlauf und Medien bleiben strikt lokal auf deinem Mac. Lege Aufbewahrungsfristen fest und schließe sensible Apps wie Passwortmanager aus.
- **Natives macOS-Gefühl**: Schlanke Menüleisten-App mit horizontalem oder vertikalem Panel, Universeller Zwischenablage und Sparkle-Updates.

## Voraussetzungen

- **macOS 26.0** oder neuer
- Zum Kompilieren aus dem Quellcode:
  - **Xcode** (mit macOS 26 SDK)
  - **[Tuist](https://tuist.io/)** (verwaltet `Project.swift` und den Workspace)
  - **[mise](https://mise.jdx.dev/)** *(optional, für Aufgaben-Kurzbefehle in `mise.toml`)*

## Aus dem Quellcode bauen

### Mit `mise` (empfohlen)

```bash
git clone https://github.com/qier222/Kumu.git
cd Kumu
mise trust
mise run dev
```

Weitere verfügbare Aufgaben:

```bash
mise run generate   # Kumu.xcworkspace mit Tuist erzeugen
mise run build      # Debug-Konfiguration bauen
mise run release    # Release-Konfiguration bauen
mise run test       # Unit-Tests ausführen
```

### Direkt mit Tuist & Xcode

```bash
tuist install
tuist generate --no-open
open Kumu.xcworkspace
```

### Code-Signierung für lokale Builds

In diesem Repository ist keine persönliche Apple Development Team ID fest eingetragen. Für lokale Builds:

1. Wähle dein eigenes **Team** in Xcode unter **Signing & Capabilities**, oder
2. Kopiere [`Configs/Signing.local.xcconfig.example`](Configs/Signing.local.xcconfig.example) nach `Configs/Signing.local.xcconfig` (in `.gitignore`) und setze `DEVELOPMENT_TEAM = <YOUR_TEAM_ID>`.

## Projektstruktur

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

## Hinweise zu Drittanbietern

Kumu enthält einen minimalen LGPL-Build von **FFmpeg** (mit statisch verlinktem **libdav1d**) für Metadaten und Vorschaubilder von Videoformaten, die AVFoundation nicht nativ unterstützt (`mkv`, `webm`, `flv`, `avi`), sowie mehrere Open-Source-Swift-Pakete.

Details und Anleitungen zum Neucompilieren findest du in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) und [Kumu/Resources/FFmpeg/FFmpeg-README.md](Kumu/Resources/FFmpeg/FFmpeg-README.md).

## Lizenz

Kumu steht unter der **GNU General Public License v3.0 (GPL-3.0)**. Den vollständigen Lizenztext findest du in [LICENSE](LICENSE).
