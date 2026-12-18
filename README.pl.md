<p align="center">
  <a href="README.md">English</a> | <a href="README.zh-CN.md">简体中文</a> | <a href="README.zh-TW.md">繁體中文</a> | <a href="README.ja.md">日本語</a> | <a href="README.ko.md">한국어</a> | <a href="README.fr.md">Français</a> | <a href="README.de.md">Deutsch</a> | <a href="README.es.md">Español</a> | <a href="README.ru.md">Русский</a> | <a href="README.pt.md">Português</a> | <a href="README.id.md">Bahasa Indonesia</a> | <a href="README.it.md">Italiano</a> | <a href="README.tr.md">Türkçe</a> | <a href="README.vi.md">Tiếng Việt</a> | <a href="README.th.md">ไทย</a> | <strong>Polski</strong> | <a href="README.nl.md">Nederlands</a>
</p>

# Kumu

**Skopiuj raz, wklejaj zawsze.**  
*Natywny menedżer schowka, którego brakowało w macOS.*

Kumu to natywny, dbający o prywatność menedżer schowka dla macOS zbudowany w SwiftUI, SwiftData i AppKit. Każde kopiowanie trafia do przejrzystej biblioteki kart z błyskawicznym wyszukiwaniem — tekst, linki, obrazy, pliki, wideo, tekst sformatowany i kolory masz zawsze pod ręką.

[Pobierz na Mac](https://github.com/qier222/Kumu/releases/latest)

![Interfejs menedżera schowka Kumu pokazujący karty tekstu, obrazów, linków, kolorów i promptów](docs/images/kumu-hero.png)

## Funkcje

- **Karty wielu typów**: Automatycznie porządkuje zwykły tekst, tekst sformatowany (RTF/HTML), linki z podglądem, obrazy, pliki, wideo (z miniaturami) oraz kody kolorów.
- **Kolekcje**: Grupuj często używane fragmenty, prompty, linki i materiały projektowe we własnych kolekcjach. Czyszczenie historii nie narusza zapisanych kolekcji.
- **Obsługa z klawiatury**: Wywołuj Kumu z dowolnego miejsca skrótem (`⌘⇧V`), wyszukuj natychmiast, poruszaj się klawiaturą, podglądaj Spacją i wklejaj bezpośrednio lub bez formatowania.
- **Wbudowany próbnik kolorów**: Pobieraj dowolny kolor z ekranu, zapisuj w historii i kopiuj w wybranym formacie (HEX, RGB, HSL, CMYK i inne).
- **Prywatność przede wszystkim**: Cała historia i media pozostają wyłącznie lokalnie na Twoim Macu. Ustaw okres przechowywania i wyklucz wrażliwe aplikacje, np. menedżery haseł.
- **Natywne wrażenia macOS**: Lekka aplikacja na pasku menu z panelem poziomym lub pionowym, Uniwersalnym schowkiem oraz automatycznymi aktualizacjami Sparkle.

## Wymagania

- **macOS 26.0** lub nowszy
- Do budowania ze źródeł:
  - **Xcode** (z macOS 26 SDK)
  - **[Tuist](https://tuist.io/)** (zarządza `Project.swift` i generowaniem workspace)
  - **[mise](https://mise.jdx.dev/)** *(opcjonalnie, do skrótów zadań w `mise.toml`)*

## Budowanie ze źródeł

### Z użyciem `mise` (zalecane)

```bash
git clone https://github.com/qier222/Kumu.git
cd Kumu
mise trust
mise run dev
```

Inne dostępne zadania:

```bash
mise run generate   # Wygeneruj Kumu.xcworkspace przez Tuist
mise run build      # Zbuduj konfigurację Debug
mise run release    # Zbuduj konfigurację Release
mise run test       # Uruchom testy jednostkowe
```

### Bezpośrednio przez Tuist i Xcode

```bash
tuist install
tuist generate --no-open
open Kumu.xcworkspace
```

### Podpisywanie kodu dla buildów lokalnych

W repozytorium nie zapisano osobistego Apple Development Team ID. Aby budować i uruchamiać lokalnie:

1. Wybierz własny **Team** w zakładce **Signing & Capabilities** w Xcode, albo
2. Skopiuj [`Configs/Signing.local.xcconfig.example`](Configs/Signing.local.xcconfig.example) do `Configs/Signing.local.xcconfig` (w `.gitignore`) i ustaw `DEVELOPMENT_TEAM = <YOUR_TEAM_ID>`.

## Struktura projektu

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

## Informacje o komponentach firm trzecich

Kumu zawiera minimalną kompilację LGPL **FFmpeg** (ze statycznie dołączonym **libdav1d**) do odczytu metadanych i miniatur formatów wideo nieobsługiwanych natywnie przez AVFoundation (`mkv`, `webm`, `flv`, `avi`) oraz kilka pakietów Swift open source.

Szczegóły i instrukcje ponownej kompilacji znajdują się w [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) oraz [Kumu/Resources/FFmpeg/FFmpeg-README.md](Kumu/Resources/FFmpeg/FFmpeg-README.md).

## Licencja

Kumu jest udostępniane na licencji **GNU General Public License v3.0 (GPL-3.0)**. Pełny tekst znajduje się w [LICENSE](LICENSE).
