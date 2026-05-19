#!/usr/bin/env bash
set -euo pipefail

FFMPEG_PATH="${TARGET_BUILD_DIR}/${UNLOCALIZED_RESOURCES_FOLDER_PATH}/ffmpeg"
ENTITLEMENTS_PATH="${SRCROOT}/Kumu/FFmpeg.entitlements"
DSYM_OUTPUT_PATH="${DWARF_DSYM_FOLDER_PATH}/ffmpeg.dSYM"

if [[ ! -f "$FFMPEG_PATH" ]]; then
  echo "warning: ffmpeg resource not found at $FFMPEG_PATH"
  exit 0
fi

if [[ ! -f "$ENTITLEMENTS_PATH" ]]; then
  echo "error: ffmpeg entitlements not found at $ENTITLEMENTS_PATH" >&2
  exit 1
fi

mkdir -p "$DWARF_DSYM_FOLDER_PATH"
rm -rf "$DSYM_OUTPUT_PATH"
xcrun dsymutil "$FFMPEG_PATH" -o "$DSYM_OUTPUT_PATH"

/usr/bin/codesign \
  --force \
  --sign - \
  --options runtime \
  --entitlements "$ENTITLEMENTS_PATH" \
  "$FFMPEG_PATH"

/usr/bin/codesign --verify --strict --verbose=2 "$FFMPEG_PATH"
