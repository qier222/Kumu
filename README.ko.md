<p align="center">
  <a href="README.md">English</a> | <a href="README.zh-CN.md">简体中文</a> | <a href="README.zh-TW.md">繁體中文</a> | <a href="README.ja.md">日本語</a> | <strong>한국어</strong> | <a href="README.fr.md">Français</a> | <a href="README.de.md">Deutsch</a> | <a href="README.es.md">Español</a> | <a href="README.ru.md">Русский</a> | <a href="README.pt.md">Português</a> | <a href="README.id.md">Bahasa Indonesia</a> | <a href="README.it.md">Italiano</a> | <a href="README.tr.md">Türkçe</a> | <a href="README.vi.md">Tiếng Việt</a> | <a href="README.th.md">ไทย</a> | <a href="README.pl.md">Polski</a> | <a href="README.nl.md">Nederlands</a>
</p>

# Kumu

**한 번 복사하고, 언제든 붙여넣기.**  
*macOS에 꼭 필요했던 네이티브 클립보드 매니저.*

Kumu는 SwiftUI, SwiftData, AppKit으로 제작된 프라이버시 우선 네이티브 macOS 클립보드 관리자입니다. 복사한 텍스트, 링크, 이미지, 파일, 동영상, 서식 있는 텍스트, 색상이 깔끔하고 검색 가능한 카드로 정리되어 작업 흐름을 끊지 않고 바로 꺼내 쓸 수 있습니다.

[Mac용 다운로드](https://github.com/qier222/Kumu/releases/latest)

![텍스트, 이미지, 링크, 색상, 프롬프트 카드가 표시된 Kumu 클립보드 매니저 화면](docs/images/kumu-hero.png)

## 주요 기능

- **다양한 콘텐츠 카드**: 일반 텍스트, 서식 있는 텍스트(RTF/HTML), 미리보기 링크, 이미지, 파일, 동영상(썸네일 자동 생성), 색상 값을 깔끔한 카드로 자동 분류합니다.
- **컬렉션**: 자주 쓰는 스니펫, 프롬프트, 링크, 프로젝트 자료를 컬렉션으로 묶어 관리하세요. 기록을 비워도 컬렉션 항목은 그대로 유지됩니다.
- **키보드 중심 워크플로**: 전역 단축키(`⌘⇧V`)로 어디서나 호출하고, 즉시 검색, 방향키 탐색, 스페이스바 미리보기, 바로 붙여넣기 및 일반 텍스트 붙여넣기를 지원합니다.
- **내장 화면 색상 추출기**: 화면의 어떤 색상이든 바로 추출해 기록에 저장하고 HEX, RGB, HSL, CMYK 등 원하는 형식으로 복사할 수 있습니다.
- **로컬 우선 프라이버시**: 모든 클립보드 기록과 미디어는 Mac 내부에만 저장됩니다. 보관 기간 설정과 비밀번호 관리자 등 민감한 앱 제외 규칙을 지원합니다.
- **네이티브 macOS 경험**: 가벼운 메뉴 막대 상주 앱으로 가로/세로 도킹 레이아웃, 유니버설 클립보드, Sparkle 자동 업데이트를 지원합니다.

## 요구 사항

- **macOS 26.0** 이상
- 소스에서 빌드하는 경우:
  - **Xcode** (macOS 26 SDK 포함)
  - **[Tuist](https://tuist.io/)** (`Project.swift` 및 워크스페이스 생성 관리)
  - **[mise](https://mise.jdx.dev/)** *(선택 사항, `mise.toml` 단축 명령 실행용)*

## 소스에서 빌드하기

### `mise` 사용 (권장)

```bash
git clone https://github.com/qier222/Kumu.git
cd Kumu
mise trust
mise run dev
```

기타 사용 가능한 작업:

```bash
mise run generate   # Tuist로 Kumu.xcworkspace 생성
mise run build      # Debug 구성 빌드
mise run release    # Release 구성 빌드
mise run test       # 유닛 테스트 실행
```

### Tuist와 Xcode 직접 사용

```bash
tuist install
tuist generate --no-open
open Kumu.xcworkspace
```

### 로컬 빌드 코드 서명

이 저장소에는 개인 Apple Development Team ID가 하드코딩되어 있지 않습니다. 로컬에서 빌드 및 실행하려면 다음 중 하나를 선택하세요:

1. Xcode의 **Signing & Capabilities** 탭에서 본인의 **Team**을 선택하거나,
2. [`Configs/Signing.local.xcconfig.example`](Configs/Signing.local.xcconfig.example)을 `Configs/Signing.local.xcconfig`(gitignore 처리됨)로 복사하고 `DEVELOPMENT_TEAM = <YOUR_TEAM_ID>`를 설정합니다.

## 프로젝트 구조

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

## 서드파티 고지

Kumu는 AVFoundation이 기본 지원하지 않는 동영상 형식(`mkv`, `webm`, `flv`, `avi`)의 메타데이터와 썸네일을 추출하기 위해 최소 구성 LGPL **FFmpeg**(**libdav1d** 정적 링크) 및 여러 오픈소스 Swift 패키지를 사용합니다.

자세한 내용과 재빌드 방법은 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 및 [Kumu/Resources/FFmpeg/FFmpeg-README.md](Kumu/Resources/FFmpeg/FFmpeg-README.md)를 참고하세요.

## 라이선스

Kumu는 **GNU General Public License v3.0 (GPL-3.0)** 라이선스로 배포됩니다. 전문은 [LICENSE](LICENSE)에서 확인할 수 있습니다.
