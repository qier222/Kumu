#!/usr/bin/env bash
set -euo pipefail

FFMPEG_PATH="${TARGET_BUILD_DIR}/${UNLOCALIZED_RESOURCES_FOLDER_PATH}/ffmpeg"
DSYM_OUTPUT_PATH="${DWARF_DSYM_FOLDER_PATH}/ffmpeg.dSYM"
SIGNING_IDENTITY="${EXPANDED_CODE_SIGN_IDENTITY:-${CODE_SIGN_IDENTITY:-}}"
CODE_SIGN_ARGS=(--force --options runtime)

if [[ ! -f "$FFMPEG_PATH" ]]; then
  echo "warning: ffmpeg resource not found at $FFMPEG_PATH"
  exit 0
fi

mkdir -p "$DWARF_DSYM_FOLDER_PATH"
rm -rf "$DSYM_OUTPUT_PATH"
xcrun dsymutil "$FFMPEG_PATH" -o "$DSYM_OUTPUT_PATH"

if [[ "${CODE_SIGNING_ALLOWED:-YES}" != "NO" && -n "$SIGNING_IDENTITY" && "$SIGNING_IDENTITY" != "-" ]]; then
  CODE_SIGN_ARGS+=(--sign "$SIGNING_IDENTITY")
  if [[ "${CONFIGURATION:-}" == "Distribution" || "${OTHER_CODE_SIGN_FLAGS:-}" == *"--timestamp"* ]]; then
    CODE_SIGN_ARGS+=(--timestamp)
  fi
else
  CODE_SIGN_ARGS+=(--sign -)
fi

/usr/bin/codesign "${CODE_SIGN_ARGS[@]}" "$FFMPEG_PATH"

/usr/bin/codesign --verify --strict --verbose=2 "$FFMPEG_PATH"
