<p align="center">
  <a href="README.md">English</a> | <a href="README.zh-CN.md">简体中文</a> | <a href="README.zh-TW.md">繁體中文</a> | <a href="README.ja.md">日本語</a> | <a href="README.ko.md">한국어</a> | <strong>Français</strong> | <a href="README.de.md">Deutsch</a> | <a href="README.es.md">Español</a> | <a href="README.ru.md">Русский</a> | <a href="README.pt.md">Português</a> | <a href="README.id.md">Bahasa Indonesia</a> | <a href="README.it.md">Italiano</a> | <a href="README.tr.md">Türkçe</a> | <a href="README.vi.md">Tiếng Việt</a> | <a href="README.th.md">ไทย</a> | <a href="README.pl.md">Polski</a> | <a href="README.nl.md">Nederlands</a>
</p>

# Kumu

**Copiez une fois, collez à tout moment.**  
*Le gestionnaire de presse-papiers qui manquait à macOS.*

Kumu est un gestionnaire de presse-papiers natif pour macOS conçu avec SwiftUI, SwiftData et AppKit, respectueux de votre vie privée. Chaque copie devient une carte claire et facile à retrouver — texte, liens, images, fichiers, vidéos, texte enrichi ou couleurs — sans jamais interrompre votre flux de travail.

[Télécharger pour Mac](https://github.com/qier222/Kumu/releases/latest)

![Interface du gestionnaire de presse-papiers Kumu affichant textes, images, liens, couleurs et prompts](docs/images/kumu-hero.png)

## Fonctionnalités

- **Cartes multi-types** : Classe automatiquement texte brut, texte enrichi (RTF/HTML), liens avec aperçu, images, fichiers, vidéos (avec vignettes) et codes couleur.
- **Collections** : Regroupez vos extraits fréquents, prompts, liens et ressources dans des collections dédiées. Effacer l’historique laisse vos collections intactes.
- **Flux axé clavier** : Ouvrez Kumu partout avec un raccourci global (`⌘⇧V`), recherchez instantanément, naviguez au clavier, prévisualisez avec Espace et collez directement ou sans mise en forme.
- **Pipette de couleur intégrée** : Prélevez n’importe quelle couleur à l’écran, enregistrez-la dans l’historique et copiez-la au format souhaité (HEX, RGB, HSL, CMYK, etc.).
- **Privé par conception** : Tout reste strictement local sur votre Mac. Configurez la durée de conservation et excluez les apps sensibles comme les gestionnaires de mots de passe.
- **Expérience macOS native** : App légère dans la barre des menus, panneau ancrable horizontalement ou verticalement, Presse-papiers universel et mises à jour automatiques Sparkle.

## Prérequis

- **macOS 26.0** ou ultérieur
- Pour compiler depuis les sources :
  - **Xcode** (avec le SDK macOS 26)
  - **[Tuist](https://tuist.io/)** (gère `Project.swift` et la génération du workspace)
  - **[mise](https://mise.jdx.dev/)** *(optionnel, pour les raccourcis de tâches dans `mise.toml`)*

## Compiler depuis les sources

### Avec `mise` (recommandé)

```bash
git clone https://github.com/qier222/Kumu.git
cd Kumu
mise trust
mise run dev
```

Autres tâches disponibles :

```bash
mise run generate   # Générer Kumu.xcworkspace via Tuist
mise run build      # Compiler en configuration Debug
mise run release    # Compiler en configuration Release
mise run test       # Exécuter les tests unitaires
```

### Directement avec Tuist et Xcode

```bash
tuist install
tuist generate --no-open
open Kumu.xcworkspace
```

### Signature de code pour les builds locaux

Aucun Apple Development Team ID personnel n’est codé en dur dans ce dépôt. Pour compiler et exécuter localement :

1. Sélectionnez votre propre **Team** dans l’onglet **Signing & Capabilities** de Xcode, ou
2. Copiez [`Configs/Signing.local.xcconfig.example`](Configs/Signing.local.xcconfig.example) vers `Configs/Signing.local.xcconfig` (ignoré par git) et définissez `DEVELOPMENT_TEAM = <YOUR_TEAM_ID>`.

## Structure du projet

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

## Licences tierces

Kumu embarque une version LGPL minimale de **FFmpeg** (avec **libdav1d** lié statiquement) pour extraire les métadonnées et vignettes des formats vidéo non pris en charge nativement par AVFoundation (`mkv`, `webm`, `flv`, `avi`), ainsi que plusieurs paquets Swift open source.

Consultez [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) et [Kumu/Resources/FFmpeg/FFmpeg-README.md](Kumu/Resources/FFmpeg/FFmpeg-README.md) pour tous les détails et instructions de recompilation.

## Licence

Kumu est distribué sous licence **GNU General Public License v3.0 (GPL-3.0)**. Voir [LICENSE](LICENSE) pour le texte complet.
