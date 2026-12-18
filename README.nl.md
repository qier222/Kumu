<p align="center">
  <a href="README.md">English</a> | <a href="README.zh-CN.md">简体中文</a> | <a href="README.zh-TW.md">繁體中文</a> | <a href="README.ja.md">日本語</a> | <a href="README.ko.md">한국어</a> | <a href="README.fr.md">Français</a> | <a href="README.de.md">Deutsch</a> | <a href="README.es.md">Español</a> | <a href="README.ru.md">Русский</a> | <a href="README.pt.md">Português</a> | <a href="README.id.md">Bahasa Indonesia</a> | <a href="README.it.md">Italiano</a> | <a href="README.tr.md">Türkçe</a> | <a href="README.vi.md">Tiếng Việt</a> | <a href="README.th.md">ไทย</a> | <a href="README.pl.md">Polski</a> | <strong>Nederlands</strong>
</p>

# Kumu

**Eén keer kopiëren, altijd plakken.**  
*De native klembordbeheerder die macOS miste.*

Kumu is een native, privacygerichte klembordbeheerder voor macOS, gebouwd met SwiftUI, SwiftData en AppKit. Elke kopie wordt een overzichtelijke, direct doorzoekbare kaart — tekst, links, afbeeldingen, bestanden, video’s, opgemaakte tekst en kleuren — zonder je workflow te onderbreken.

[Download voor Mac](https://github.com/qier222/Kumu/releases/latest)

![Interface van Kumu klembordbeheerder met kaarten voor tekst, afbeeldingen, links, kleuren en prompts](docs/images/kumu-hero.png)

## Functies

- **Kaarten voor elk type**: Ordent automatisch platte tekst, opgemaakte tekst (RTF/HTML), links met voorbeeldweergave, afbeeldingen, bestanden, video’s (met miniatuur) en kleurcodes.
- **Verzamelingen**: Bundel veelgebruikte fragmenten, prompts, links en projectmateriaal in eigen verzamelingen. Het wissen van de geschiedenis laat verzamelingen ongemoeid.
- **Toetsenbord-eerst workflow**: Roep Kumu overal op met een globale sneltoets (`⌘⇧V`), zoek direct, navigeer met het toetsenbord, bekijk voorbeelden met de spatiebalk en plak direct of als platte tekst.
- **Ingebouwde schermkleurkiezer**: Pak elke kleur rechtstreeks van je scherm, bewaar deze in de geschiedenis en kopieer in het gewenste formaat (HEX, RGB, HSL, CMYK en meer).
- **Privacy voorop**: Alle geschiedenis en media blijven strikt lokaal op je Mac. Stel bewaartermijnen in en negeer gevoelige apps zoals wachtwoordmanagers.
- **Native macOS-ervaring**: Lichte menubalk-app met horizontaal of verticaal paneel, Universeel klembord en automatische Sparkle-updates.

## Vereisten

- **macOS 26.0** of nieuwer
- Om vanaf broncode te bouwen:
  - **Xcode** (met macOS 26 SDK)
  - **[Tuist](https://tuist.io/)** (beheert `Project.swift` en workspace-generatie)
  - **[mise](https://mise.jdx.dev/)** *(optioneel, voor taaksnelkoppelingen in `mise.toml`)*

## Bouwen vanaf broncode

### Met `mise` (aanbevolen)

```bash
git clone https://github.com/qier222/Kumu.git
cd Kumu
mise trust
mise run dev
```

Overige beschikbare taken:

```bash
mise run generate   # Genereer Kumu.xcworkspace via Tuist
mise run build      # Bouw de Debug-configuratie
mise run release    # Bouw de Release-configuratie
mise run test       # Voer de unit tests uit
```

### Rechtstreeks met Tuist & Xcode

```bash
tuist install
tuist generate --no-open
open Kumu.xcworkspace
```

### Code signing voor lokale builds

Er is geen persoonlijke Apple Development Team ID vastgelegd in deze repository. Om lokaal te bouwen en uit te voeren:

1. Kies je eigen **Team** op het tabblad **Signing & Capabilities** in Xcode, of
2. Kopieer [`Configs/Signing.local.xcconfig.example`](Configs/Signing.local.xcconfig.example) naar `Configs/Signing.local.xcconfig` (in `.gitignore`) en stel `DEVELOPMENT_TEAM = <YOUR_TEAM_ID>` in.

## Projectstructuur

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

## Kennisgevingen van derden

Kumu bevat een minimale LGPL-build van **FFmpeg** (met statisch gelinkte **libdav1d**) voor metadata en miniaturen van videoformaten die AVFoundation niet native ondersteunt (`mkv`, `webm`, `flv`, `avi`), en gebruikt diverse open-source Swift-pakketten.

Zie [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) en [Kumu/Resources/FFmpeg/FFmpeg-README.md](Kumu/Resources/FFmpeg/FFmpeg-README.md) voor volledige details en herbouwinstructies.

## Licentie

Kumu is gelicentieerd onder de **GNU General Public License v3.0 (GPL-3.0)**. Zie [LICENSE](LICENSE) voor de volledige licentietekst.
