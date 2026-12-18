<p align="center">
  <a href="README.md">English</a> | <a href="README.zh-CN.md">简体中文</a> | <a href="README.zh-TW.md">繁體中文</a> | <a href="README.ja.md">日本語</a> | <a href="README.ko.md">한국어</a> | <a href="README.fr.md">Français</a> | <a href="README.de.md">Deutsch</a> | <a href="README.es.md">Español</a> | <a href="README.ru.md">Русский</a> | <a href="README.pt.md">Português</a> | <a href="README.id.md">Bahasa Indonesia</a> | <a href="README.it.md">Italiano</a> | <a href="README.tr.md">Türkçe</a> | <strong>Tiếng Việt</strong> | <a href="README.th.md">ไทย</a> | <a href="README.pl.md">Polski</a> | <a href="README.nl.md">Nederlands</a>
</p>

# Kumu

**Sao chép một lần, dán bất cứ lúc nào.**  
*Trình quản lý bảng nhớ tạm thuần macOS bạn luôn mong đợi.*

Kumu là ứng dụng quản lý bảng nhớ tạm thuần macOS đề cao quyền riêng tư, được xây dựng bằng SwiftUI, SwiftData và AppKit. Mọi nội dung bạn sao chép — văn bản, liên kết, hình ảnh, tệp, video, văn bản định dạng và mã màu — đều được sắp xếp thành thẻ gọn gàng, tìm kiếm tức thì mà không làm gián đoạn công việc.

[Tải cho Mac](https://github.com/qier222/Kumu/releases/latest)

![Giao diện trình quản lý bảng nhớ tạm Kumu hiển thị thẻ văn bản, hình ảnh, liên kết, màu sắc và prompt](docs/images/kumu-hero.png)

## Tính năng nổi bật

- **Thẻ đa định dạng**: Tự động phân loại văn bản thuần, văn bản định dạng (RTF/HTML), liên kết kèm xem trước, hình ảnh, tệp, video (tự tạo ảnh bìa) và mã màu.
- **Bộ sưu tập**: Gom các đoạn văn bản, prompt, liên kết và tài nguyên dự án hay dùng vào từng Bộ sưu tập riêng. Xóa Lịch sử sẽ không ảnh hưởng đến Bộ sưu tập.
- **Ưu tiên bàn phím**: Gọi Kumu ở bất kỳ đâu bằng phím tắt toàn cục (`⌘⇧V`), tìm kiếm ngay lập tức, điều hướng bằng phím mũi tên, nhấn Phím cách để xem trước và dán trực tiếp hoặc dán văn bản thuần.
- **Bộ lấy màu màn hình tích hợp**: Lấy bất kỳ màu nào trên màn hình, lưu vào lịch sử và sao chép theo định dạng bạn muốn (HEX, RGB, HSL, CMYK, v.v.).
- **Riêng tư từ thiết kế**: Toàn bộ lịch sử và tệp phương tiện chỉ lưu cục bộ trên máy Mac. Hỗ trợ tùy chỉnh thời hạn lưu và bỏ qua ứng dụng nhạy cảm như trình quản lý mật khẩu.
- **Trải nghiệm macOS thuần túy**: Nhẹ nhàng trên thanh menu, hỗ trợ bố cục ngang hoặc dọc, Bảng nhớ tạm chung (Universal Clipboard) và tự động cập nhật qua Sparkle.

## Yêu cầu hệ thống

- **macOS 26.0** trở lên
- Để biên dịch từ mã nguồn:
  - **Xcode** (kèm macOS 26 SDK)
  - **[Tuist](https://tuist.io/)** (quản lý `Project.swift` và tạo workspace)
  - **[mise](https://mise.jdx.dev/)** *(tùy chọn, dùng chạy tác vụ nhanh trong `mise.toml`)*

## Biên dịch từ mã nguồn

### Dùng `mise` (khuyên dùng)

```bash
git clone https://github.com/qier222/Kumu.git
cd Kumu
mise trust
mise run dev
```

Các tác vụ khác:

```bash
mise run generate   # Tạo Kumu.xcworkspace bằng Tuist
mise run build      # Biên dịch bản Debug
mise run release    # Biên dịch bản Release
mise run test       # Chạy bộ kiểm thử đơn vị
```

### Dùng trực tiếp Tuist & Xcode

```bash
tuist install
tuist generate --no-open
open Kumu.xcworkspace
```

### Ký mã cho bản build cục bộ

Kho mã này không gắn cứng Apple Development Team ID cá nhân. Để biên dịch và chạy cục bộ:

1. Chọn **Team** của bạn trong thẻ **Signing & Capabilities** của Xcode, hoặc
2. Sao chép [`Configs/Signing.local.xcconfig.example`](Configs/Signing.local.xcconfig.example) thành `Configs/Signing.local.xcconfig` (đã có trong `.gitignore`) và điền `DEVELOPMENT_TEAM = <YOUR_TEAM_ID>`.

## Cấu trúc dự án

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

## Thông báo bên thứ ba

Kumu tích hợp bản dựng LGPL tinh gọn của **FFmpeg** (liên kết tĩnh **libdav1d**) để đọc siêu dữ liệu và ảnh bìa cho các định dạng video AVFoundation chưa hỗ trợ sẵn (`mkv`, `webm`, `flv`, `avi`), cùng nhiều gói Swift mã nguồn mở.

Xem [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) và [Kumu/Resources/FFmpeg/FFmpeg-README.md](Kumu/Resources/FFmpeg/FFmpeg-README.md) để biết chi tiết và hướng dẫn biên dịch lại.

## Giấy phép

Kumu được phát hành theo giấy phép **GNU General Public License v3.0 (GPL-3.0)**. Xem toàn văn tại [LICENSE](LICENSE).
