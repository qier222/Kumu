<p align="center">
  <a href="README.md">English</a> | <strong>简体中文</strong> | <a href="README.zh-TW.md">繁體中文</a> | <a href="README.ja.md">日本語</a> | <a href="README.ko.md">한국어</a> | <a href="README.fr.md">Français</a> | <a href="README.de.md">Deutsch</a> | <a href="README.es.md">Español</a> | <a href="README.ru.md">Русский</a> | <a href="README.pt.md">Português</a> | <a href="README.id.md">Bahasa Indonesia</a> | <a href="README.it.md">Italiano</a> | <a href="README.tr.md">Türkçe</a> | <a href="README.vi.md">Tiếng Việt</a> | <a href="README.th.md">ไทย</a> | <a href="README.pl.md">Polski</a> | <a href="README.nl.md">Nederlands</a>
</p>

# Kumu

**一次复制，随时粘贴。**  
*专为 macOS 打造的剪贴板管理器。*

Kumu 是一款注重隐私的原生 macOS 剪贴板管理工具，基于 SwiftUI、SwiftData 与 AppKit 构建。每一次复制都会被整理成清晰可检索的卡片——无论是文本、富文本、链接、图片、文件、视频还是颜色，都能在不打断当前工作流的前提下随时取用。

[下载 macOS 版](https://github.com/qier222/Kumu/releases/latest)

![Kumu 剪贴板管理器界面预览，展示文本、图片、富文本、链接与颜色卡片](docs/images/kumu-hero.png)

## 核心特性

- **多类型卡片**：自动识别并整理纯文本、富文本（RTF/HTML）、链接（含网页预览与图标）、图片、文件、视频（含封面抽帧）以及颜色值。
- **合集收纳**：将常用片段、Prompt、链接或项目素材归类到不同的合集（Collection）中。清除剪贴板历史时，合集中的内容不会受到影响。
- **全键盘工作流**：通过全局快捷键（`⌘⇧V`）随时唤出，支持快速搜索、全键盘导航、空格键预览、回车/双击直接粘贴，以及粘贴为纯文本。
- **内置屏幕取色器**：直接从屏幕任意位置取色并保存到历史记录，支持按 HEX、RGB、HSL、CMYK 等多种格式复制。
- **隐私优先，本地存储**：所有剪贴板历史和媒体文件仅保存在你的 Mac 本地，不上传云端；支持自定义历史保留时间，并可忽略密码管理器等敏感应用。
- **原生 macOS 体验**：轻量菜单栏常驻应用，支持水平/垂直停靠布局、通用剪贴板（Universal Clipboard），以及直接分发版的 Sparkle 自动更新。

## 环境要求

- **macOS 26.0** 及以上版本
- 从源码构建需要：
  - **Xcode**（包含 macOS 26 SDK）
  - **[Tuist](https://tuist.io/)**（用于根据 `Project.swift` 生成工程与工作区）
  - **[mise](https://mise.jdx.dev/)** *（可选，用于运行 `mise.toml` 中定义的快捷任务）*

## 从源码构建

### 使用 `mise`（推荐）

```bash
git clone https://github.com/qier222/Kumu.git
cd Kumu
mise trust
mise run dev
```

其他常用任务：

```bash
mise run generate   # 使用 Tuist 生成 Kumu.xcworkspace
mise run build      # 构建 Debug 版本
mise run release    # 构建 Release 版本
mise run test       # 运行单元测试
```

### 直接使用 Tuist 与 Xcode

```bash
tuist install
tuist generate --no-open
open Kumu.xcworkspace
```

### 本地构建签名配置

仓库中未硬编码个人 Apple Development Team ID。本地构建时任选其一即可：

1. 在 Xcode 的 **Signing & Capabilities** 中选择你自己的 **Team**；或
2. 复制 [`Configs/Signing.local.xcconfig.example`](Configs/Signing.local.xcconfig.example) 为 `Configs/Signing.local.xcconfig`（已被 `.gitignore` 忽略），填入 `DEVELOPMENT_TEAM = <你的 Team ID>`。

## 项目结构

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

## 第三方组件声明

Kumu 内置了裁剪版 LGPL **FFmpeg**（静态链接 **libdav1d**），用于为 AVFoundation 不原生支持的视频格式（`mkv`、`webm`、`flv`、`avi`）读取元数据与抽取封面，同时使用了多个开源 Swift Package 依赖。

完整许可证声明与从源码重新编译说明请参阅 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 和 [Kumu/Resources/FFmpeg/FFmpeg-README.md](Kumu/Resources/FFmpeg/FFmpeg-README.md)。

## 开源协议

Kumu 基于 **GNU General Public License v3.0 (GPL-3.0)** 协议开源，完整条款请参阅 [LICENSE](LICENSE)。
