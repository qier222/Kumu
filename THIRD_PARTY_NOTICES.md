# Third-Party Notices

Kumu incorporates or bundles the following third-party open-source software.

---

## Bundled Binaries

### FFmpeg

- **Website**: <https://ffmpeg.org/>
- **License**: GNU Lesser General Public License (LGPL) version 2.1 or later (<https://www.gnu.org/licenses/old-licenses/lgpl-2.1.html>)
- **Usage**: A minimal `ffmpeg` binary is bundled at `Kumu/Resources/FFmpeg/ffmpeg` to inspect video metadata and extract thumbnail frames for video formats not natively handled by AVFoundation (`mkv`, `webm`, `flv`, `avi`).
- **Build configuration**: Built from official FFmpeg source using `scripts/buildMinimalFFmpeg.sh` without `--enable-gpl` or `--enable-nonfree`. See `Kumu/Resources/FFmpeg/FFmpeg-README.md` for details and instructions to rebuild the binary from source.

### dav1d (`libdav1d`)

- **Website**: <https://code.videolan.org/videolan/dav1d>
- **License**: BSD 2-Clause "Simplified" License
- **Usage**: Statically linked into the bundled `ffmpeg` binary to provide AV1 software decoding across all macOS hardware.

```text
Copyright © 2018-2025, VideoLAN and dav1d authors
All rights reserved.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are met:

1. Redistributions of source code must retain the above copyright notice, this
   list of conditions and the following disclaimer.

2. Redistributions in binary form must reproduce the above copyright notice,
   this list of conditions and the following disclaimer in the documentation
   and/or other materials provided with the distribution.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT OWNER OR CONTRIBUTORS BE LIABLE FOR
ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
(INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND
ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```

---

## Swift Package Dependencies

Declared in `Tuist/Package.swift`:

| Package | Repository | License |
| --- | --- | --- |
| `swift-log` | <https://github.com/apple/swift-log> | Apache-2.0 |
| `SwiftSoup` | <https://github.com/scinfu/SwiftSoup> | MIT |
| `Defaults` | <https://github.com/sindresorhus/Defaults> | MIT |
| `KeyboardShortcuts` | <https://github.com/sindresorhus/KeyboardShortcuts> | MIT |
| `swiftui-introspect` | <https://github.com/siteline/swiftui-introspect> | MIT |
| `LaunchAtLogin-Modern` | <https://github.com/sindresorhus/LaunchAtLogin-Modern> | MIT |
| `PermissionFlow` | <https://github.com/jaywcjlove/PermissionFlow> | MIT |
| `Sparkle` | <https://github.com/sparkle-project/Sparkle> | MIT |
