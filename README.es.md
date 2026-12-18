<p align="center">
  <a href="README.md">English</a> | <a href="README.zh-CN.md">简体中文</a> | <a href="README.zh-TW.md">繁體中文</a> | <a href="README.ja.md">日本語</a> | <a href="README.ko.md">한국어</a> | <a href="README.fr.md">Français</a> | <a href="README.de.md">Deutsch</a> | <strong>Español</strong> | <a href="README.ru.md">Русский</a> | <a href="README.pt.md">Português</a> | <a href="README.id.md">Bahasa Indonesia</a> | <a href="README.it.md">Italiano</a> | <a href="README.tr.md">Türkçe</a> | <a href="README.vi.md">Tiếng Việt</a> | <a href="README.th.md">ไทย</a> | <a href="README.pl.md">Polski</a> | <a href="README.nl.md">Nederlands</a>
</p>

# Kumu

**Copia una vez, pega cuando quieras.**  
*El gestor de portapapeles nativo que le faltaba a macOS.*

Kumu es un gestor de portapapeles nativo para macOS centrado en la privacidad y construido con SwiftUI, SwiftData y AppKit. Cada copia se organiza en tarjetas limpias y fáciles de buscar —texto, enlaces, imágenes, archivos, vídeos, texto enriquecido y colores— sin interrumpir tu ritmo de trabajo.

[Descargar para Mac](https://github.com/qier222/Kumu/releases/latest)

![Interfaz del gestor de portapapeles Kumu con tarjetas de texto, imágenes, enlaces, colores y prompts](docs/images/kumu-hero.png)

## Características

- **Tarjetas multitipo**: Organiza automáticamente texto plano, texto enriquecido (RTF/HTML), enlaces con vista previa, imágenes, archivos, vídeos (con miniatura) y códigos de color.
- **Colecciones**: Agrupa fragmentos frecuentes, prompts, enlaces y recursos de proyectos en colecciones personalizadas. Borrar el historial no afecta a tus colecciones.
- **Flujo pensado para teclado**: Abre Kumu desde cualquier lugar con un atajo global (`⌘⇧V`), busca al instante, navega con el teclado, previsualiza con Espacio y pega directamente o sin formato.
- **Selector de color en pantalla**: Captura cualquier color directamente desde tu pantalla, guárdalo en el historial y cópialo en el formato que prefieras (HEX, RGB, HSL, CMYK y más).
- **Privacidad por diseño**: Todo tu historial y archivos multimedia se guardan únicamente en tu Mac. Configura límites de retención e ignora apps sensibles como gestores de contraseñas.
- **Experiencia nativa en macOS**: App ligera en la barra de menús con panel acoplable horizontal o vertical, Portapapeles universal y actualizaciones automáticas con Sparkle.

## Requisitos

- **macOS 26.0** o posterior
- Para compilar desde el código fuente:
  - **Xcode** (con macOS 26 SDK)
  - **[Tuist](https://tuist.io/)** (gestiona `Project.swift` y el workspace)
  - **[mise](https://mise.jdx.dev/)** *(opcional, para atajos de tareas en `mise.toml`)*

## Compilar desde el código fuente

### Usando `mise` (recomendado)

```bash
git clone https://github.com/qier222/Kumu.git
cd Kumu
mise trust
mise run dev
```

Otras tareas disponibles:

```bash
mise run generate   # Generar Kumu.xcworkspace con Tuist
mise run build      # Compilar configuración Debug
mise run release    # Compilar configuración Release
mise run test       # Ejecutar pruebas unitarias
```

### Usando Tuist y Xcode directamente

```bash
tuist install
tuist generate --no-open
open Kumu.xcworkspace
```

### Firma de código para compilaciones locales

No hay ningún Apple Development Team ID personal incluido en este repositorio. Para compilar y ejecutar localmente:

1. Selecciona tu propio **Team** en la pestaña **Signing & Capabilities** de Xcode, o
2. Copia [`Configs/Signing.local.xcconfig.example`](Configs/Signing.local.xcconfig.example) a `Configs/Signing.local.xcconfig` (ignorado por git) y define `DEVELOPMENT_TEAM = <YOUR_TEAM_ID>`.

## Estructura del proyecto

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

## Avisos de terceros

Kumu incluye una compilación LGPL mínima de **FFmpeg** (con **libdav1d** enlazado estáticamente) para extraer metadatos y miniaturas de formatos de vídeo no soportados nativamente por AVFoundation (`mkv`, `webm`, `flv`, `avi`), junto con varios paquetes Swift de código abierto.

Consulta [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) y [Kumu/Resources/FFmpeg/FFmpeg-README.md](Kumu/Resources/FFmpeg/FFmpeg-README.md) para más detalles e instrucciones de compilación.

## Licencia

Kumu se distribuye bajo la licencia **GNU General Public License v3.0 (GPL-3.0)**. Consulta [LICENSE](LICENSE) para ver el texto completo.
