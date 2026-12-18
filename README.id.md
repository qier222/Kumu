<p align="center">
  <a href="README.md">English</a> | <a href="README.zh-CN.md">简体中文</a> | <a href="README.zh-TW.md">繁體中文</a> | <a href="README.ja.md">日本語</a> | <a href="README.ko.md">한국어</a> | <a href="README.fr.md">Français</a> | <a href="README.de.md">Deutsch</a> | <a href="README.es.md">Español</a> | <a href="README.ru.md">Русский</a> | <a href="README.pt.md">Português</a> | <strong>Bahasa Indonesia</strong> | <a href="README.it.md">Italiano</a> | <a href="README.tr.md">Türkçe</a> | <a href="README.vi.md">Tiếng Việt</a> | <a href="README.th.md">ไทย</a> | <a href="README.pl.md">Polski</a> | <a href="README.nl.md">Nederlands</a>
</p>

# Kumu

**Salin Sekali, Tempel Kapan Saja.**  
*Pengelola papan klip asli yang selama ini hilang di macOS.*

Kumu adalah pengelola papan klip native untuk macOS yang mengutamakan privasi, dibangun dengan SwiftUI, SwiftData, dan AppKit. Setiap salinan tersusun rapi menjadi kartu yang mudah dicari — teks, tautan, gambar, file, video, teks kaya, maupun warna — tanpa mengganggu alur kerja Anda.

[Unduh untuk Mac](https://github.com/qier222/Kumu/releases/latest)

![Antarmuka pengelola papan klip Kumu menampilkan kartu teks, gambar, tautan, warna, dan prompt](docs/images/kumu-hero.png)

## Fitur Utama

- **Kartu Multi-Tipe**: Mengelompokkan teks polos, teks kaya (RTF/HTML), tautan dengan pratinjau, gambar, file, video (dengan thumbnail), dan kode warna secara otomatis.
- **Koleksi**: Kumpulkan cuplikan penting, prompt, tautan, dan bahan proyek ke dalam Koleksi khusus. Menghapus Riwayat tidak akan menghapus isi Koleksi.
- **Alur Kerja Serba Keyboard**: Panggil Kumu dari mana saja dengan pintasan global (`⌘⇧V`), cari seketika, navigasi dengan keyboard, pratinjau dengan Spasi, lalu tempel langsung atau sebagai teks polos.
- **Pemilih Warna Layar Bawaan**: Ambil warna langsung dari layar, simpan ke riwayat, dan salin dalam format pilihan Anda (HEX, RGB, HSL, CMYK, dan lainnya).
- **Privasi Sejak Awal**: Seluruh riwayat dan media tetap tersimpan lokal di Mac Anda. Atur durasi penyimpanan dan kecualikan aplikasi sensitif seperti pengelola kata sandi.
- **Pengalaman Native macOS**: Ringan di bar menu dengan panel horizontal atau vertikal, dukungan Papan Klip Universal, serta pembaruan otomatis Sparkle.

## Persyaratan

- **macOS 26.0** atau lebih baru
- Untuk membangun dari kode sumber:
  - **Xcode** (dengan macOS 26 SDK)
  - **[Tuist](https://tuist.io/)** (mengelola `Project.swift` dan pembuatan workspace)
  - **[mise](https://mise.jdx.dev/)** *(opsional, untuk pintasan tugas di `mise.toml`)*

## Membangun dari Kode Sumber

### Menggunakan `mise` (disarankan)

```bash
git clone https://github.com/qier222/Kumu.git
cd Kumu
mise trust
mise run dev
```

Tugas lain yang tersedia:

```bash
mise run generate   # Buat Kumu.xcworkspace melalui Tuist
mise run build      # Bangun konfigurasi Debug
mise run release    # Bangun konfigurasi Release
mise run test       # Jalankan unit test
```

### Langsung dengan Tuist & Xcode

```bash
tuist install
tuist generate --no-open
open Kumu.xcworkspace
```

### Code Signing untuk Build Lokal

Tidak ada Apple Development Team ID pribadi yang ditanam di repositori ini. Untuk membangun dan menjalankan secara lokal:

1. Pilih **Team** Anda sendiri di tab **Signing & Capabilities** Xcode, atau
2. Salin [`Configs/Signing.local.xcconfig.example`](Configs/Signing.local.xcconfig.example) ke `Configs/Signing.local.xcconfig` (diabaikan git) lalu isi `DEVELOPMENT_TEAM = <YOUR_TEAM_ID>`.

## Struktur Proyek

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

## Pemberitahuan Pihak Ketiga

Kumu menyertakan build LGPL minimal dari **FFmpeg** (dengan **libdav1d** tertaut statis) untuk membaca metadata dan thumbnail format video yang belum didukung native oleh AVFoundation (`mkv`, `webm`, `flv`, `avi`), serta beberapa paket Swift sumber terbuka.

Lihat [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) dan [Kumu/Resources/FFmpeg/FFmpeg-README.md](Kumu/Resources/FFmpeg/FFmpeg-README.md) untuk rincian lengkap dan panduan build ulang.

## Lisensi

Kumu dilisensikan di bawah **GNU General Public License v3.0 (GPL-3.0)**. Lihat [LICENSE](LICENSE) untuk teks lisensi lengkap.
