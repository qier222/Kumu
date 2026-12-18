<p align="center">
  <a href="README.md">English</a> | <a href="README.zh-CN.md">简体中文</a> | <a href="README.zh-TW.md">繁體中文</a> | <a href="README.ja.md">日本語</a> | <a href="README.ko.md">한국어</a> | <a href="README.fr.md">Français</a> | <a href="README.de.md">Deutsch</a> | <a href="README.es.md">Español</a> | <a href="README.ru.md">Русский</a> | <a href="README.pt.md">Português</a> | <a href="README.id.md">Bahasa Indonesia</a> | <strong>Italiano</strong> | <a href="README.tr.md">Türkçe</a> | <a href="README.vi.md">Tiếng Việt</a> | <a href="README.th.md">ไทย</a> | <a href="README.pl.md">Polski</a> | <a href="README.nl.md">Nederlands</a>
</p>

# Kumu

**Copia una volta, incolla quando vuoi.**  
*Il gestore di appunti nativo che mancava su macOS.*

Kumu è un gestore di appunti nativo per macOS progettato con SwiftUI, SwiftData e AppKit nel pieno rispetto della privacy. Ogni copia diventa una scheda ordinata e subito ricercabile — testo, link, immagini, file, video, testo formattato e colori — senza interrompere il tuo lavoro.

[Scarica per Mac](https://github.com/qier222/Kumu/releases/latest)

![Interfaccia del gestore di appunti Kumu con schede di testo, immagini, link, colori e prompt](docs/images/kumu-hero.png)

## Funzionalità

- **Schede multi-formato**: Organizza automaticamente testo semplice, testo formattato (RTF/HTML), link con anteprima, immagini, file, video (con miniatura) e colori.
- **Raccolte**: Raggruppa snippet ricorrenti, prompt, link e materiali di progetto in raccolte personalizzate. Cancellare la cronologia non tocca le raccolte.
- **Flusso pensato per la tastiera**: Richiama Kumu ovunque con la scorciatoia globale (`⌘⇧V`), cerca all’istante, naviga da tastiera, usa la barra spaziatrice per l’anteprima e incolla direttamente o senza formattazione.
- **Selettore colore integrato**: Cattura qualsiasi colore dallo schermo, salvalo nella cronologia e copialo nel formato preferito (HEX, RGB, HSL, CMYK e altri).
- **Privacy al centro**: Cronologia e file restano esclusivamente sul tuo Mac. Imposta limiti di conservazione ed escludi app sensibili come i gestori di password.
- **Esperienza macOS nativa**: App leggera nella barra dei menu con pannello orizzontale o verticale, Appunti condivisi e aggiornamenti automatici Sparkle.

## Requisiti

- **macOS 26.0** o successivo
- Per compilare dal codice sorgente:
  - **Xcode** (con macOS 26 SDK)
  - **[Tuist](https://tuist.io/)** (gestisce `Project.swift` e il workspace)
  - **[mise](https://mise.jdx.dev/)** *(opzionale, per i comandi rapidi in `mise.toml`)*

## Compilazione dal sorgente

### Con `mise` (consigliato)

```bash
git clone https://github.com/qier222/Kumu.git
cd Kumu
mise trust
mise run dev
```

Altre attività disponibili:

```bash
mise run generate   # Genera Kumu.xcworkspace con Tuist
mise run build      # Compila la configurazione Debug
mise run release    # Compila la configurazione Release
mise run test       # Esegui gli unit test
```

### Direttamente con Tuist e Xcode

```bash
tuist install
tuist generate --no-open
open Kumu.xcworkspace
```

### Firma del codice per build locali

Nessun Apple Development Team ID personale è inserito nel repository. Per compilare ed eseguire in locale:

1. Seleziona il tuo **Team** nella scheda **Signing & Capabilities** di Xcode, oppure
2. Copia [`Configs/Signing.local.xcconfig.example`](Configs/Signing.local.xcconfig.example) in `Configs/Signing.local.xcconfig` (ignorato da git) e imposta `DEVELOPMENT_TEAM = <YOUR_TEAM_ID>`.

## Struttura del progetto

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

## Note di terze parti

Kumu include una build LGPL minima di **FFmpeg** (con **libdav1d** collegato staticamente) per estrarre metadati e miniature dai formati video non supportati nativamente da AVFoundation (`mkv`, `webm`, `flv`, `avi`), oltre a diversi pacchetti Swift open source.

Vedi [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) e [Kumu/Resources/FFmpeg/FFmpeg-README.md](Kumu/Resources/FFmpeg/FFmpeg-README.md) per dettagli e istruzioni di ricompilazione.

## Licenza

Kumu è rilasciato sotto licenza **GNU General Public License v3.0 (GPL-3.0)**. Consulta [LICENSE](LICENSE) per il testo completo.
