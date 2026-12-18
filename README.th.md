<p align="center">
  <a href="README.md">English</a> | <a href="README.zh-CN.md">简体中文</a> | <a href="README.zh-TW.md">繁體中文</a> | <a href="README.ja.md">日本語</a> | <a href="README.ko.md">한국어</a> | <a href="README.fr.md">Français</a> | <a href="README.de.md">Deutsch</a> | <a href="README.es.md">Español</a> | <a href="README.ru.md">Русский</a> | <a href="README.pt.md">Português</a> | <a href="README.id.md">Bahasa Indonesia</a> | <a href="README.it.md">Italiano</a> | <a href="README.tr.md">Türkçe</a> | <a href="README.vi.md">Tiếng Việt</a> | <strong>ไทย</strong> | <a href="README.pl.md">Polski</a> | <a href="README.nl.md">Nederlands</a>
</p>

# Kumu

**คัดลอกครั้งเดียว วางได้ทุกเมื่อ**  
*ตัวจัดการคลิปบอร์ดแบบเนทีฟที่ macOS ขาดหายไป*

Kumu คือแอปจัดการคลิปบอร์ดแบบเนทีฟสำหรับ macOS ที่เน้นความเป็นส่วนตัว พัฒนาด้วย SwiftUI, SwiftData และ AppKit ทุกสิ่งที่คุณคัดลอกจะถูกจัดระเบียบเป็นการ์ดที่ค้นหาได้ทันที ไม่ว่าจะเป็นข้อความ ลิงก์ รูปภาพ ไฟล์ วิดีโอ ข้อความจัดรูปแบบ หรือค่าสี โดยไม่ขัดจังหวะการทำงานของคุณ

[ดาวน์โหลดสำหรับ Mac](https://github.com/qier222/Kumu/releases/latest)

![หน้าจอตัวจัดการคลิปบอร์ด Kumu แสดงการ์ดข้อความ รูปภาพ ลิงก์ สี และพรอมต์](docs/images/kumu-hero.png)

## ความสามารถเด่น

- **การ์ดหลากหลายประเภท**: จัดหมวดหมู่ข้อความธรรมดา ข้อความจัดรูปแบบ (RTF/HTML) ลิงก์พร้อมตัวอย่าง รูปภาพ ไฟล์ วิดีโอ (สร้างภาพปกอัตโนมัติ) และค่าสีอย่างเป็นระเบียบ
- **คอลเลกชัน**: รวบรวมข้อความที่ใช้บ่อย พรอมต์ ลิงก์ และข้อมูลโปรเจกต์ไว้ในคอลเลกชันส่วนตัว การล้างประวัติจะไม่ลบรายการในคอลเลกชัน
- **ใช้งานลื่นไหลด้วยคีย์บอร์ด**: เรียก Kumu ได้ทุกที่ด้วยปุ่มลัด (`⌘⇧V`) ค้นหาทันที เลื่อนดูด้วยคีย์บอร์ด กด Spacebar เพื่อดูตัวอย่าง และวางตรงหรือวางเป็นข้อความธรรมดาได้
- **ตัวดูดสีหน้าจอในตัว**: ดูดสีจากจุดใดก็ได้บนหน้าจอ บันทึกลงประวัติ และคัดลอกในรูปแบบที่ต้องการ (HEX, RGB, HSL, CMYK และอื่นๆ)
- **เน้นความเป็นส่วนตัวเป็นหลัก**: ประวัติคลิปบอร์ดและไฟล์ทั้งหมดเก็บไว้ในเครื่อง Mac เท่านั้น ตั้งระยะเวลาการเก็บและยกเว้นแอปสำคัญอย่างตัวจัดการรหัสผ่านได้
- **ประสบการณ์แบบเนทีฟของ macOS**: เบาและทำงานบนแถบเมนู รองรับเลย์เอาต์แนวนอน/แนวตั้ง คลิปบอร์ดกลาง และการอัปเดตอัตโนมัติผ่าน Sparkle

## ความต้องการของระบบ

- **macOS 26.0** หรือใหม่กว่า
- สำหรับการคอมไพล์จากซอร์สโค้ด:
  - **Xcode** (พร้อม macOS 26 SDK)
  - **[Tuist](https://tuist.io/)** (จัดการ `Project.swift` และสร้างเวิร์กสเปซ)
  - **[mise](https://mise.jdx.dev/)** *(ไม่บังคับ ใช้รันคำสั่งลัดใน `mise.toml`)*

## การบิลด์จากซอร์สโค้ด

### ใช้ `mise` (แนะนำ)

```bash
git clone https://github.com/qier222/Kumu.git
cd Kumu
mise trust
mise run dev
```

คำสั่งอื่นๆ ที่ใช้งานได้:

```bash
mise run generate   # สร้าง Kumu.xcworkspace ด้วย Tuist
mise run build      # บิลด์เวอร์ชัน Debug
mise run release    # บิลด์เวอร์ชัน Release
mise run test       # รันชุดทดสอบ Unit Test
```

### ใช้ Tuist และ Xcode โดยตรง

```bash
tuist install
tuist generate --no-open
open Kumu.xcworkspace
```

### การลงนามโค้ดสำหรับบิลด์ในเครื่อง

คลังนี้ไม่ได้ฝัง Apple Development Team ID ส่วนตัวไว้ หากต้องการบิลด์และรันในเครื่อง:

1. เลือก **Team** ของคุณเองในแท็บ **Signing & Capabilities** ของ Xcode หรือ
2. คัดลอก [`Configs/Signing.local.xcconfig.example`](Configs/Signing.local.xcconfig.example) เป็น `Configs/Signing.local.xcconfig` (อยู่ใน `.gitignore`) แล้วกำหนด `DEVELOPMENT_TEAM = <YOUR_TEAM_ID>`

## โครงสร้างโปรเจกต์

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

## ประกาศซอฟต์แวร์บุคคลที่สาม

Kumu แนบ **FFmpeg** รุ่น LGPL แบบประหยัดขนาด (ลิงก์ **libdav1d** แบบสแตติก) เพื่อดึงเมทาดาทาและภาพปกจากไฟล์วิดีโอที่ AVFoundation ไม่รองรับโดยตรง (`mkv`, `webm`, `flv`, `avi`) พร้อมด้วยแพ็กเกจ Swift โอเพนซอร์สหลายรายการ

ดูรายละเอียดทั้งหมดและวิธีบิลด์ใหม่ได้ที่ [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) และ [Kumu/Resources/FFmpeg/FFmpeg-README.md](Kumu/Resources/FFmpeg/FFmpeg-README.md)

## สัญญาอนุญาต

Kumu เผยแพร่ภายใต้ **GNU General Public License v3.0 (GPL-3.0)** ดูรายละเอียดฉบับเต็มได้ที่ [LICENSE](LICENSE)
