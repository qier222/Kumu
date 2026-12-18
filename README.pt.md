<p align="center">
  <a href="README.md">English</a> | <a href="README.zh-CN.md">简体中文</a> | <a href="README.zh-TW.md">繁體中文</a> | <a href="README.ja.md">日本語</a> | <a href="README.ko.md">한국어</a> | <a href="README.fr.md">Français</a> | <a href="README.de.md">Deutsch</a> | <a href="README.es.md">Español</a> | <a href="README.ru.md">Русский</a> | <strong>Português</strong> | <a href="README.id.md">Bahasa Indonesia</a> | <a href="README.it.md">Italiano</a> | <a href="README.tr.md">Türkçe</a> | <a href="README.vi.md">Tiếng Việt</a> | <a href="README.th.md">ไทย</a> | <a href="README.pl.md">Polski</a> | <a href="README.nl.md">Nederlands</a>
</p>

# Kumu

**Copie uma vez, cole quando quiser.**  
*O gerenciador de área de transferência que faltava no macOS.*

O Kumu é um gerenciador de área de transferência nativo para macOS focado em privacidade, feito com SwiftUI, SwiftData e AppKit. Cada cópia vira um cartão limpo e pesquisável — texto, links, imagens, arquivos, vídeos, texto formatado e cores — para você recuperar tudo sem quebrar o ritmo.

[Baixar para Mac](https://github.com/qier222/Kumu/releases/latest)

![Interface do gerenciador de área de transferência Kumu mostrando cartões de texto, imagens, links, cores e prompts](docs/images/kumu-hero.png)

## Recursos

- **Cartões multitipo**: Organiza automaticamente texto simples, texto formatado (RTF/HTML), links com pré-visualização, imagens, arquivos, vídeos (com miniaturas) e cores.
- **Coleções**: Agrupe trechos frequentes, prompts, links e referências de projetos em coleções personalizadas. Limpar o histórico mantém suas coleções intactas.
- **Fluxo pensado para o teclado**: Abra o Kumu de qualquer lugar com um atalho global (`⌘⇧V`), busque na hora, navegue pelo teclado, pré-visualize com a barra de espaço e cole diretamente ou sem formatação.
- **Seletor de cores integrado**: Capture qualquer cor direto da tela, salve no histórico e copie no formato desejado (HEX, RGB, HSL, CMYK e mais).
- **Privacidade em primeiro lugar**: Todo o histórico e arquivos ficam apenas no seu Mac. Defina períodos de retenção e ignore apps sensíveis como gerenciadores de senhas.
- **Experiência nativa no macOS**: App leve na barra de menus com painel horizontal ou vertical, Área de Transferência Universal e atualizações automáticas via Sparkle.

## Requisitos

- **macOS 26.0** ou posterior
- Para compilar a partir do código-fonte:
  - **Xcode** (com macOS 26 SDK)
  - **[Tuist](https://tuist.io/)** (gerencia `Project.swift` e o workspace)
  - **[mise](https://mise.jdx.dev/)** *(opcional, para atalhos de tarefas em `mise.toml`)*

## Compilando a partir do código-fonte

### Usando `mise` (recomendado)

```bash
git clone https://github.com/qier222/Kumu.git
cd Kumu
mise trust
mise run dev
```

Outras tarefas disponíveis:

```bash
mise run generate   # Gerar Kumu.xcworkspace via Tuist
mise run build      # Compilar configuração Debug
mise run release    # Compilar configuração Release
mise run test       # Executar testes unitários
```

### Usando Tuist e Xcode diretamente

```bash
tuist install
tuist generate --no-open
open Kumu.xcworkspace
```

### Assinatura de código para builds locais

Nenhum Apple Development Team ID pessoal está fixado neste repositório. Para compilar e executar localmente:

1. Selecione sua própria **Team** na aba **Signing & Capabilities** do Xcode, ou
2. Copie [`Configs/Signing.local.xcconfig.example`](Configs/Signing.local.xcconfig.example) para `Configs/Signing.local.xcconfig` (ignorado pelo git) e defina `DEVELOPMENT_TEAM = <YOUR_TEAM_ID>`.

## Estrutura do projeto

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

## Avisos de terceiros

O Kumu inclui um build LGPL mínimo do **FFmpeg** (com **libdav1d** linkado estaticamente) para extrair metadados e miniaturas de formatos de vídeo não suportados nativamente pelo AVFoundation (`mkv`, `webm`, `flv`, `avi`), além de pacotes Swift de código aberto.

Veja [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) e [Kumu/Resources/FFmpeg/FFmpeg-README.md](Kumu/Resources/FFmpeg/FFmpeg-README.md) para detalhes completos e instruções de recompilação.

## Licença

O Kumu é licenciado sob a **GNU General Public License v3.0 (GPL-3.0)**. Consulte [LICENSE](LICENSE) para o texto completo.
