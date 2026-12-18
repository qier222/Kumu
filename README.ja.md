<p align="center">
  <a href="README.md">English</a> | <a href="README.zh-CN.md">简体中文</a> | <a href="README.zh-TW.md">繁體中文</a> | <strong>日本語</strong> | <a href="README.ko.md">한국어</a> | <a href="README.fr.md">Français</a> | <a href="README.de.md">Deutsch</a> | <a href="README.es.md">Español</a> | <a href="README.ru.md">Русский</a> | <a href="README.pt.md">Português</a> | <a href="README.id.md">Bahasa Indonesia</a> | <a href="README.it.md">Italiano</a> | <a href="README.tr.md">Türkçe</a> | <a href="README.vi.md">Tiếng Việt</a> | <a href="README.th.md">ไทย</a> | <a href="README.pl.md">Polski</a> | <a href="README.nl.md">Nederlands</a>
</p>

# Kumu

**一度コピーすれば、いつでもペースト。**  
*macOS に欲しかったネイティブ・クリップボードマネージャー。*

Kumu は SwiftUI・SwiftData・AppKit で作られた、プライバシー重視の macOS ネイティブクリップボード管理アプリです。コピーしたテキスト、リンク、画像、ファイル、動画、リッチテキスト、カラーが検索しやすいカードとして整理され、作業の流れを止めずにすぐ取り出せます。

[Mac 版をダウンロード](https://github.com/qier222/Kumu/releases/latest)

![テキスト・画像・リンク・カラー・プロンプトのカードを表示する Kumu の画面](docs/images/kumu-hero.png)

## 主な機能

- **多彩なカード表示**：プレーンテキスト、リッチテキスト（RTF/HTML）、プレビュー付きリンク、画像、ファイル、動画（サムネイル自動生成）、カラーコードを見やすく整理します。
- **コレクション**：よく使うスニペット、プロンプト、リンク、プロジェクト素材をコレクションにまとめられます。履歴を消去してもコレクション内の項目は残ります。
- **キーボード中心の操作**：グローバルショートカット（`⌘⇧V`）でどこからでも呼び出し、即時検索、キーボード移動、スペースキーでのプレビュー、直接ペーストやプレーンテキストペーストに対応。
- **画面カラーピッカー内蔵**：画面上の任意の色を抽出して履歴に保存し、HEX・RGB・HSL・CMYK など好みの形式でコピーできます。
- **ローカル完結のプライバシー設計**：クリップボード履歴とメディアはすべて Mac 内にのみ保存。保存期間の設定やパスワード管理アプリ等の除外ルールにも対応しています。
- **ネイティブ macOS 体験**：メニューバー常駐の軽量アプリ。水平・垂直ドック切り替え、ユニバーサルクリップボード、Sparkle 自動アップデートに対応。

## 動作環境

- **macOS 26.0** 以降
- ソースからビルドする場合：
  - **Xcode**（macOS 26 SDK 対応）
  - **[Tuist](https://tuist.io/)**（`Project.swift` とワークスペース生成に使用）
  - **[mise](https://mise.jdx.dev/)** *（任意：`mise.toml` のタスク実行用）*

## ソースからのビルド

### `mise` を使う（推奨）

```bash
git clone https://github.com/qier222/Kumu.git
cd Kumu
mise trust
mise run dev
```

その他のタスク：

```bash
mise run generate   # Tuist で Kumu.xcworkspace を生成
mise run build      # Debug 構成をビルド
mise run release    # Release 構成をビルド
mise run test       # ユニットテストを実行
```

### Tuist と Xcode を直接使う

```bash
tuist install
tuist generate --no-open
open Kumu.xcworkspace
```

### ローカルビルド時のコード署名

このリポジトリには個人の Apple Development Team ID は含まれていません。ローカルでビルド・実行するには以下のいずれかを設定してください：

1. Xcode の **Signing & Capabilities** タブでご自身の **Team** を選択する、または
2. [`Configs/Signing.local.xcconfig.example`](Configs/Signing.local.xcconfig.example) を `Configs/Signing.local.xcconfig`（gitignore 対象）にコピーし、`DEVELOPMENT_TEAM = <YOUR_TEAM_ID>` を指定します。

## プロジェクト構成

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

## サードパーティ表記

Kumu は AVFoundation 非対応の動画形式（`mkv`、`webm`、`flv`、`avi`）からメタデータやサムネイルを取得するため、最小構成の LGPL 版 **FFmpeg**（**libdav1d** 静的リンク）およびオープンソース Swift パッケージを同梱・利用しています。

詳細と再ビルド手順は [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) および [Kumu/Resources/FFmpeg/FFmpeg-README.md](Kumu/Resources/FFmpeg/FFmpeg-README.md) をご覧ください。

## ライセンス

Kumu は **GNU General Public License v3.0 (GPL-3.0)** のもとで公開されています。全文は [LICENSE](LICENSE) をご参照ください。
