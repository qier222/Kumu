#!/usr/bin/env bash

set -euo pipefail

BUNDLE_ID="com.0xtangerine.kumu"

log() {
  printf '[reset-release-defaults] %s\n' "$*"
}

log "Resetting Kumu Release UserDefaults (${BUNDLE_ID})"
log "Quit the Release app first if it is running, so it cannot rewrite cached preferences."

if defaults read "${BUNDLE_ID}" >/dev/null 2>&1; then
  defaults delete "${BUNDLE_ID}"
  log "Deleted ${BUNDLE_ID}"
else
  log "No defaults domain found for ${BUNDLE_ID}"
fi
