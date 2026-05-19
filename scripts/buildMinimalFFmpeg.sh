#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

usage() {
  cat <<'USAGE'
为 Kumu 构建裁剪版 ffmpeg，用于视频时长解析和封面抽帧。

用法：
  scripts/buildMinimalFFmpeg.sh

环境变量：
  FFMPEG_VERSION                 FFmpeg 版本，默认 8.1
  FFMPEG_TARBALL                 已下载的 ffmpeg-*.tar.xz 路径
  FFMPEG_SOURCE_DIR              已解压的 FFmpeg 源码目录
  BUILD_DIR                      构建缓存目录，默认 build/ffmpeg-minimal
  OUTPUT_DIR                     输出目录，默认 Kumu/Resources/FFmpeg
  ARCH                           目标架构，默认当前机器架构
  MACOSX_DEPLOYMENT_TARGET       最低 macOS 版本，默认 13.0
  JOBS                           并行构建任务数，默认 CPU 核心数
  ENABLE_DAV1D                   是否启用 libdav1d AV1 软件解码，默认 1
  DAV1D_SOURCE_BUILD             是否从源码静态构建 dav1d，默认 1
  DAV1D_VERSION                  自动构建 dav1d 的版本，默认 1.5.3
  DAV1D_PREFIX                   已安装 dav1d 的前缀路径

产物只包含 ffmpeg，并只启用 mkv、webm、flv、avi 时长探测和首帧/封面 PNG 抽取所需组件。
USAGE
}

if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
  usage
  exit 0
fi

FFMPEG_VERSION="${FFMPEG_VERSION:-8.1}"
ARCH="${ARCH:-$(uname -m)}"
MACOSX_DEPLOYMENT_TARGET="${MACOSX_DEPLOYMENT_TARGET:-13.0}"
BUILD_DIR="${BUILD_DIR:-"$ROOT_DIR/build/ffmpeg-minimal"}"
OUTPUT_DIR="${OUTPUT_DIR:-"$ROOT_DIR/Kumu/Resources/FFmpeg"}"
INSTALL_DIR="$BUILD_DIR/install-$ARCH"
ENABLE_DAV1D="${ENABLE_DAV1D:-1}"
DAV1D_SOURCE_BUILD="${DAV1D_SOURCE_BUILD:-1}"
DAV1D_VERSION="${DAV1D_VERSION:-1.5.3}"

if [[ -z "${JOBS:-}" ]]; then
  JOBS="$(sysctl -n hw.ncpu 2>/dev/null || getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)"
fi

case "$ARCH" in
  arm64 | x86_64)
    ;;
  *)
    echo "Unsupported ARCH: $ARCH" >&2
    exit 1
    ;;
esac

mkdir -p "$BUILD_DIR" "$OUTPUT_DIR"

if [[ -n "${FFMPEG_SOURCE_DIR:-}" ]]; then
  SOURCE_DIR="$FFMPEG_SOURCE_DIR"
else
  SOURCE_DIR="$BUILD_DIR/ffmpeg-$FFMPEG_VERSION"
  TARBALL="${FFMPEG_TARBALL:-"$BUILD_DIR/ffmpeg-$FFMPEG_VERSION.tar.xz"}"

  if [[ ! -f "$TARBALL" ]]; then
    echo "Downloading FFmpeg $FFMPEG_VERSION..."
    curl -fL --retry 3 \
      "https://ffmpeg.org/releases/ffmpeg-$FFMPEG_VERSION.tar.xz" \
      -o "$TARBALL"
  fi

  if [[ ! -d "$SOURCE_DIR" ]]; then
    echo "Extracting $TARBALL..."
    tar -xf "$TARBALL" -C "$BUILD_DIR"
  fi
fi

if [[ ! -x "$SOURCE_DIR/configure" ]]; then
  echo "FFmpeg source directory is invalid: $SOURCE_DIR" >&2
  exit 1
fi

SDKROOT="${SDKROOT:-$(xcrun --sdk macosx --show-sdk-path)}"
CC="${CC:-$(xcrun -find clang)}"
CXX="${CXX:-$(xcrun -find clang++)}"

configure_pkg_config_path() {
  local prefix
  for prefix in "${DAV1D_PREFIX:-}" \
    "$BUILD_DIR/dav1d-install-$ARCH" \
    /opt/homebrew/opt/dav1d \
    /usr/local/opt/dav1d; do
    if [[ -n "$prefix" && -f "$prefix/lib/pkgconfig/dav1d.pc" ]]; then
      export PKG_CONFIG_PATH="$prefix/lib/pkgconfig:${PKG_CONFIG_PATH:-}"
      return 0
    fi
  done

  pkg-config --exists dav1d 2>/dev/null
}

patch_dav1d_pc_for_static_linking() {
  local dav1d_pc="$1"
  if [[ -f "$dav1d_pc" ]]; then
    /usr/bin/perl -0pi -e 's/Libs:\s+-L\$\{libdir\}\s+-ldav1d/Libs: \${libdir}\/libdav1d.a/' "$dav1d_pc"
  fi
}

build_dav1d_if_needed() {
  if [[ "$ENABLE_DAV1D" != "1" ]]; then
    return 0
  fi

  local dav1d_install="$BUILD_DIR/dav1d-install-$ARCH"
  if [[ -f "$dav1d_install/lib/pkgconfig/dav1d.pc" ]]; then
    patch_dav1d_pc_for_static_linking "$dav1d_install/lib/pkgconfig/dav1d.pc"
    export PKG_CONFIG_PATH="$dav1d_install/lib/pkgconfig:${PKG_CONFIG_PATH:-}"
    return 0
  fi

  if [[ "$DAV1D_SOURCE_BUILD" != "1" ]] \
    && configure_pkg_config_path \
    && pkg-config --exists dav1d 2>/dev/null; then
    return 0
  fi

  if ! command -v meson >/dev/null || ! command -v ninja >/dev/null; then
    echo "libdav1d is required for AV1 software decoding." >&2
    echo "Install meson and ninja, or set DAV1D_PREFIX to an existing dav1d install." >&2
    exit 1
  fi

  local dav1d_archive="$BUILD_DIR/dav1d-$DAV1D_VERSION.tar.bz2"
  local dav1d_source="$BUILD_DIR/dav1d-$DAV1D_VERSION"
  local dav1d_build="$BUILD_DIR/dav1d-build-$ARCH"

  if [[ ! -f "$dav1d_archive" ]]; then
    echo "Downloading dav1d $DAV1D_VERSION..."
    curl -fL --retry 3 \
      "https://code.videolan.org/videolan/dav1d/-/archive/$DAV1D_VERSION/dav1d-$DAV1D_VERSION.tar.bz2" \
      -o "$dav1d_archive"
  fi

  if [[ ! -d "$dav1d_source" ]]; then
    echo "Extracting $dav1d_archive..."
    tar -xf "$dav1d_archive" -C "$BUILD_DIR"
  fi

  rm -rf "$dav1d_build"
  CFLAGS="-arch $ARCH -isysroot $SDKROOT -mmacosx-version-min=$MACOSX_DEPLOYMENT_TARGET" \
    LDFLAGS="-arch $ARCH -isysroot $SDKROOT -mmacosx-version-min=$MACOSX_DEPLOYMENT_TARGET" \
    meson setup "$dav1d_build" "$dav1d_source" \
      --prefix="$dav1d_install" \
      --libdir=lib \
      --buildtype=release \
      --default-library=static \
      -Denable_tools=false \
      -Denable_tests=false \
      -Denable_asm=false
  meson compile -C "$dav1d_build" -j "$JOBS"
  meson install -C "$dav1d_build"

  patch_dav1d_pc_for_static_linking "$dav1d_install/lib/pkgconfig/dav1d.pc"

  export PKG_CONFIG_PATH="$dav1d_install/lib/pkgconfig:${PKG_CONFIG_PATH:-}"
}

build_dav1d_if_needed

VIDEO_DECODERS="av1,bmp,cinepak,dvvideo,flv,h263,h264,hevc,indeo3,mjpeg,mpeg1video,mpeg2video,mpeg4,msmpeg4v1,msmpeg4v2,msmpeg4v3,msvideo1,png,rawvideo,theora,vc1,vp6,vp6a,vp6f,vp8,vp9,wmv1,wmv2,wmv3"
EXTERNAL_LIBRARY_FLAGS=()
if [[ "$ENABLE_DAV1D" == "1" ]]; then
  VIDEO_DECODERS="av1,libdav1d,bmp,cinepak,dvvideo,flv,h263,h264,hevc,indeo3,mjpeg,mpeg1video,mpeg2video,mpeg4,msmpeg4v1,msmpeg4v2,msmpeg4v3,msvideo1,png,rawvideo,theora,vc1,vp6,vp6a,vp6f,vp8,vp9,wmv1,wmv2,wmv3"
  EXTERNAL_LIBRARY_FLAGS=(
    "--pkg-config-flags=--static"
    "--enable-libdav1d"
  )
fi

CONFIGURE_FLAGS=(
  "--prefix=$INSTALL_DIR"
  "--cc=$CC"
  "--cxx=$CXX"
  "${EXTERNAL_LIBRARY_FLAGS[@]}"
  "--host-cc=$CC"
  "--host-cflags=-isysroot $SDKROOT -mmacosx-version-min=$MACOSX_DEPLOYMENT_TARGET"
  "--host-ldflags=-isysroot $SDKROOT -mmacosx-version-min=$MACOSX_DEPLOYMENT_TARGET"
  "--arch=$ARCH"
  "--target-os=darwin"
  "--sysroot=$SDKROOT"
  "--extra-cflags=-arch $ARCH -mmacosx-version-min=$MACOSX_DEPLOYMENT_TARGET"
  "--extra-ldflags=-arch $ARCH -mmacosx-version-min=$MACOSX_DEPLOYMENT_TARGET"
  "--enable-static"
  "--disable-shared"
  "--disable-autodetect"
  "--disable-everything"
  "--disable-doc"
  "--disable-debug"
  "--disable-ffplay"
  "--disable-ffprobe"
  "--disable-network"
  "--disable-avdevice"
  "--disable-swresample"
  "--enable-avcodec"
  "--enable-avformat"
  "--enable-avfilter"
  "--enable-swscale"
  "--enable-zlib"
  "--enable-small"
  "--enable-protocol=file,pipe"
  "--enable-demuxer=matroska,flv,avi,image2"
  "--enable-muxer=image2,null"
  "--enable-decoder=$VIDEO_DECODERS"
  "--enable-encoder=png"
  "--enable-parser=av1,h263,h264,hevc,mjpeg,mpeg4video,mpegvideo,png,vc1,vp3,vp8,vp9"
  "--enable-bsf=av1_frame_merge,av1_frame_split,extract_extradata,vp9_superframe_split"
  "--enable-filter=scale"
)

if [[ "$ARCH" == "x86_64" ]]; then
  CONFIGURE_FLAGS+=("--disable-x86asm")
fi

echo "Configuring minimal FFmpeg..."
(
  cd "$SOURCE_DIR"
  if [[ -f config.mak ]]; then
    make distclean
  fi
  ./configure "${CONFIGURE_FLAGS[@]}"
  rm -f ffmpeg ffmpeg_g
  make -j "$JOBS"
  make install
)

cp "$INSTALL_DIR/bin/ffmpeg" "$OUTPUT_DIR/ffmpeg"
strip -x "$OUTPUT_DIR/ffmpeg" || true
codesign --force --sign - --options runtime --entitlements "$ROOT_DIR/Kumu/FFmpeg.entitlements" "$OUTPUT_DIR/ffmpeg"

echo "Built: $OUTPUT_DIR/ffmpeg"
"$OUTPUT_DIR/ffmpeg" -hide_banner -version | head -n 1
du -sh "$OUTPUT_DIR/ffmpeg"
