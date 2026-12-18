<p align="center">
  <a href="README.md">English</a> | <a href="README.zh-CN.md">简体中文</a> | <strong>繁體中文</strong> | <a href="README.ja.md">日本語</a> | <a href="README.ko.md">한국어</a> | <a href="README.fr.md">Français</a> | <a href="README.de.md">Deutsch</a> | <a href="README.es.md">Español</a> | <a href="README.ru.md">Русский</a> | <a href="README.pt.md">Português</a> | <a href="README.id.md">Bahasa Indonesia</a> | <a href="README.it.md">Italiano</a> | <a href="README.tr.md">Türkçe</a> | <a href="README.vi.md">Tiếng Việt</a> | <a href="README.th.md">ไทย</a> | <a href="README.pl.md">Polski</a> | <a href="README.nl.md">Nederlands</a>
</p>

# Kumu

**一次複製，隨時貼上。**  
*為 macOS 打造的原生剪貼簿管理工具。*

Kumu 是一款重視隱私的原生 macOS 剪貼簿管理器，以 SwiftUI、SwiftData 與 AppKit 開發。每次複製都會整理成清晰、可即時搜尋的卡片——無論是純文字、豐富文字、連結、圖片、檔案、影片或顏色，都能在不打斷工作節奏的情況下快速取用。

[下載 macOS 版](https://github.com/qier222/Kumu/releases/latest)

![Kumu 剪貼簿管理器介面預覽，呈現文字、圖片、連結、顏色與提示詞卡片](docs/images/kumu-hero.png)

## 主要特色

- **多類型卡片**：自動辨識並整理純文字、豐富文字（RTF/HTML）、含預覽的連結、圖片、檔案、影片（含縮圖擷取）以及色碼。
- **合集整理**：將常用片段、Prompt、連結或專案素材分類到自訂合集中。清除歷史紀錄時，合集內的項目會完整保留。
- **鍵盤優先工作流**：隨時透過全域快速鍵（`⌘⇧V`）喚出，支援即時搜尋、全鍵盤導覽、空白鍵預覽、直接貼上或以純文字貼上。
- **內建螢幕取色器**：直接從螢幕任意位置取色並存入歷史紀錄，支援以 HEX、RGB、HSL、CMYK 等格式複製。
- **隱私優先、本機儲存**：所有剪貼簿歷史與媒體檔案均只儲存在你的 Mac 本機；可自訂保留期限，並忽略密碼管理器等敏感 App。
- **原生 macOS 體驗**：輕量選單列常駐應用，支援水平與垂直停靠版面、通用剪貼簿（Universal Clipboard）及 Sparkle 自動更新。

## 系統需求

- **macOS 26.0** 或以上版本
- 從原始碼建置需要：
  - **Xcode**（含 macOS 26 SDK）
  - **[Tuist](https://tuist.io/)**（負責 `Project.swift` 與工作區產生）
  - **[mise](https://mise.jdx.dev/)** *（選用，用於執行 `mise.toml` 內的快捷指令）*

## 從原始碼建置

### 使用 `mise`（推薦）

```bash
git clone https://github.com/qier222/Kumu.git
cd Kumu
mise trust
mise run dev
```

其他可用指令：

```bash
mise run generate   # 透過 Tuist 產生 Kumu.xcworkspace
mise run build      # 建置 Debug 版本
mise run release    # 建置 Release 版本
mise run test       # 執行單元測試
```

### 直接使用 Tuist 與 Xcode

```bash
tuist install
tuist generate --no-open
open Kumu.xcworkspace
```

### 本機建置簽署設定

本儲存庫未寫死個人 Apple Development Team ID。在本機建置執行時，可擇一設定：

1. 在 Xcode 的 **Signing & Capabilities** 分頁中選擇你自己的 **Team**；或
2. 將 [`Configs/Signing.local.xcconfig.example`](Configs/Signing.local.xcconfig.example) 複製為 `Configs/Signing.local.xcconfig`（已由 `.gitignore` 忽略），並填入 `DEVELOPMENT_TEAM = <你的 Team ID>`。

## 專案結構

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

## 第三方元件聲明

Kumu 內建精簡版 LGPL **FFmpeg**（靜態連結 **libdav1d**），為 AVFoundation 未原生支援的影片格式（`mkv`、`webm`、`flv`、`avi`）擷取中繼資料與縮圖，並採用多項開源 Swift Package。

完整授權資訊與重新編譯指引請參閱 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 與 [Kumu/Resources/FFmpeg/FFmpeg-README.md](Kumu/Resources/FFmpeg/FFmpeg-README.md)。

## 授權條款

Kumu 採用 **GNU General Public License v3.0 (GPL-3.0)** 授權，完整條文請見 [LICENSE](LICENSE)。
