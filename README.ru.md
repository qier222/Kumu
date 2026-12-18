<p align="center">
  <a href="README.md">English</a> | <a href="README.zh-CN.md">简体中文</a> | <a href="README.zh-TW.md">繁體中文</a> | <a href="README.ja.md">日本語</a> | <a href="README.ko.md">한국어</a> | <a href="README.fr.md">Français</a> | <a href="README.de.md">Deutsch</a> | <a href="README.es.md">Español</a> | <strong>Русский</strong> | <a href="README.pt.md">Português</a> | <a href="README.id.md">Bahasa Indonesia</a> | <a href="README.it.md">Italiano</a> | <a href="README.tr.md">Türkçe</a> | <a href="README.vi.md">Tiếng Việt</a> | <a href="README.th.md">ไทย</a> | <a href="README.pl.md">Polski</a> | <a href="README.nl.md">Nederlands</a>
</p>

# Kumu

**Скопировал один раз — вставляй когда угодно.**  
*Нативный менеджер буфера обмена, которого не хватало macOS.*

Kumu — нативный менеджер буфера обмена для macOS с приоритетом приватности, написанный на SwiftUI, SwiftData и AppKit. Каждая копия превращается в аккуратную карточку с мгновенным поиском: текст, ссылки, изображения, файлы, видео, форматированный текст и цвета всегда под рукой.

[Скачать для Mac](https://github.com/qier222/Kumu/releases/latest)

![Интерфейс менеджера буфера обмена Kumu с карточками текста, изображений, ссылок, цветов и промптов](docs/images/kumu-hero.png)

## Возможности

- **Карточки разных типов**: Автоматически структурирует обычный и форматированный текст (RTF/HTML), ссылки с превью, изображения, файлы, видео (с генерацией миниатюр) и цветовые коды.
- **Коллекции**: Объединяйте частые фрагменты, промпты, ссылки и материалы проектов в собственные коллекции. Очистка истории не затрагивает сохранённые коллекции.
- **Управление с клавиатуры**: Вызывайте Kumu из любого приложения сочетанием (`⌘⇧V`), мгновенно ищите, перемещайтесь стрелками, открывайте предпросмотр по Пробелу и вставляйте напрямую или без форматирования.
- **Встроенная пипетка**: Захватывайте любой цвет прямо с экрана, сохраняйте его в историю и копируйте в нужном формате (HEX, RGB, HSL, CMYK и др.).
- **Приватность по умолчанию**: Вся история и медиафайлы хранятся только локально на вашем Mac. Настраивайте срок хранения и исключайте чувствительные приложения вроде менеджеров паролей.
- **Нативный опыт macOS**: Лёгкое приложение в строке меню с горизонтальной или вертикальной панелью, поддержкой Универсального буфера обмена и автообновлениями Sparkle.

## Требования

- **macOS 26.0** или новее
- Для сборки из исходного кода:
  - **Xcode** (с macOS 26 SDK)
  - **[Tuist](https://tuist.io/)** (управляет `Project.swift` и генерацией workspace)
  - **[mise](https://mise.jdx.dev/)** *(опционально, для запуска задач из `mise.toml`)*

## Сборка из исходного кода

### Через `mise` (рекомендуется)

```bash
git clone https://github.com/qier222/Kumu.git
cd Kumu
mise trust
mise run dev
```

Другие доступные задачи:

```bash
mise run generate   # Сгенерировать Kumu.xcworkspace через Tuist
mise run build      # Собрать Debug-версию
mise run release    # Собрать Release-версию
mise run test       # Запустить модульные тесты
```

### Напрямую через Tuist и Xcode

```bash
tuist install
tuist generate --no-open
open Kumu.xcworkspace
```

### Подпись кода для локальной сборки

В репозитории не зашит личный Apple Development Team ID. Для локальной сборки и запуска:

1. Выберите свою команду (**Team**) на вкладке **Signing & Capabilities** в Xcode, либо
2. Скопируйте [`Configs/Signing.local.xcconfig.example`](Configs/Signing.local.xcconfig.example) в `Configs/Signing.local.xcconfig` (в `.gitignore`) и укажите `DEVELOPMENT_TEAM = <YOUR_TEAM_ID>`.

## Структура проекта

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

## Сторонние компоненты

Kumu включает минимальную LGPL-сборку **FFmpeg** (со статически слинкованным **libdav1d**) для извлечения метаданных и миниатюр из форматов видео, не поддерживаемых AVFoundation (`mkv`, `webm`, `flv`, `avi`), а также несколько открытых Swift-пакетов.

Подробности и инструкции по пересборке см. в [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) и [Kumu/Resources/FFmpeg/FFmpeg-README.md](Kumu/Resources/FFmpeg/FFmpeg-README.md).

## Лицензия

Kumu распространяется по лицензии **GNU General Public License v3.0 (GPL-3.0)**. Полный текст доступен в [LICENSE](LICENSE).
