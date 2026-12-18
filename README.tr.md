<p align="center">
  <a href="README.md">English</a> | <a href="README.zh-CN.md">简体中文</a> | <a href="README.zh-TW.md">繁體中文</a> | <a href="README.ja.md">日本語</a> | <a href="README.ko.md">한국어</a> | <a href="README.fr.md">Français</a> | <a href="README.de.md">Deutsch</a> | <a href="README.es.md">Español</a> | <a href="README.ru.md">Русский</a> | <a href="README.pt.md">Português</a> | <a href="README.id.md">Bahasa Indonesia</a> | <a href="README.it.md">Italiano</a> | <strong>Türkçe</strong> | <a href="README.vi.md">Tiếng Việt</a> | <a href="README.th.md">ไทย</a> | <a href="README.pl.md">Polski</a> | <a href="README.nl.md">Nederlands</a>
</p>

# Kumu

**Bir Kez Kopyala, İstediğin Zaman Yapıştır.**  
*macOS’ta eksik olan yerel pano yöneticisi.*

Kumu, SwiftUI, SwiftData ve AppKit ile geliştirilmiş, gizlilik odaklı yerel bir macOS pano yöneticisidir. Kopyaladığınız her içerik — metin, bağlantı, görsel, dosya, video, zengin metin ve renk — hızla aranabilen düzenli kartlara dönüşür.

[Mac için İndir](https://github.com/qier222/Kumu/releases/latest)

![Metin, görsel, bağlantı, renk ve istem kartlarını gösteren Kumu pano yöneticisi arayüzü](docs/images/kumu-hero.png)

## Özellikler

- **Çok Türlü Kartlar**: Düz metin, zengin metin (RTF/HTML), önizlemeli bağlantılar, görseller, dosyalar, videolar (küçük resim üretimiyle) ve renk kodlarını otomatik olarak düzenler.
- **Koleksiyonlar**: Sık kullandığınız metin parçalarını, istemleri, bağlantıları ve proje notlarını özel Koleksiyonlarda toplayın. Geçmişi temizlemek koleksiyonlara dokunmaz.
- **Klavye Odaklı Akış**: Kumu’yu her yerden genel kısayolla (`⌘⇧V`) açın, anında arayın, ok tuşlarıyla gezinin, Boşluk tuşuyla önizleyin ve doğrudan ya da düz metin olarak yapıştırın.
- **Yerleşik Ekran Renk Seçici**: Ekrandan dilediğiniz rengi yakalayın, geçmişe kaydedin ve HEX, RGB, HSL, CMYK gibi biçimlerde kopyalayın.
- **Gizlilik Öncelikli**: Tüm pano geçmişi ve medya dosyaları yalnızca Mac’inizde yerel olarak saklanır. Saklama süresi belirleyebilir ve parola yöneticisi gibi hassas uygulamaları hariç tutabilirsiniz.
- **Yerel macOS Deneyimi**: Menü çubuğunda çalışan hafif uygulama; yatay/dikey panel yerleşimi, Evrensel Pano ve Sparkle otomatik güncellemeleri destekler.

## Gereksinimler

- **macOS 26.0** veya üzeri
- Kaynaktan derlemek için:
  - **Xcode** (macOS 26 SDK ile)
  - **[Tuist](https://tuist.io/)** (`Project.swift` ve çalışma alanı oluşturma)
  - **[mise](https://mise.jdx.dev/)** *(isteğe bağlı, `mise.toml` görev kısayolları için)*

## Kaynaktan Derleme

### `mise` ile (önerilen)

```bash
git clone https://github.com/qier222/Kumu.git
cd Kumu
mise trust
mise run dev
```

Diğer kullanılabilir görevler:

```bash
mise run generate   # Tuist ile Kumu.xcworkspace oluştur
mise run build      # Debug yapılandırmasını derle
mise run release    # Release yapılandırmasını derle
mise run test       # Birim testlerini çalıştır
```

### Doğrudan Tuist ve Xcode ile

```bash
tuist install
tuist generate --no-open
open Kumu.xcworkspace
```

### Yerel Derlemeler için Kod İmzalama

Bu depoda kişisel bir Apple Development Team ID gömülü değildir. Yerel olarak derleyip çalıştırmak için:

1. Xcode’daki **Signing & Capabilities** sekmesinden kendi **Team** hesabınızı seçin veya
2. [`Configs/Signing.local.xcconfig.example`](Configs/Signing.local.xcconfig.example) dosyasını `Configs/Signing.local.xcconfig` olarak kopyalayıp (gitignore kapsamındadır) `DEVELOPMENT_TEAM = <YOUR_TEAM_ID>` değerini girin.

## Proje Yapısı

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

## Üçüncü Taraf Bildirimleri

Kumu, AVFoundation tarafından yerel olarak desteklenmeyen video biçimlerinden (`mkv`, `webm`, `flv`, `avi`) üstveri ve küçük resim çıkarmak için minimal bir LGPL **FFmpeg** derlemesi (statik bağlı **libdav1d**) ve açık kaynaklı Swift paketleri içerir.

Ayrıntılar ve yeniden derleme yönergeleri için [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) ve [Kumu/Resources/FFmpeg/FFmpeg-README.md](Kumu/Resources/FFmpeg/FFmpeg-README.md) dosyalarına bakın.

## Lisans

Kumu, **GNU General Public License v3.0 (GPL-3.0)** kapsamında lisanslanmıştır. Tam metin için [LICENSE](LICENSE) dosyasına bakın.
