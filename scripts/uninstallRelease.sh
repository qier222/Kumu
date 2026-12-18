#!/usr/bin/env bash

set -euo pipefail

APP_NAME="Kumu"
BUNDLE_ID="com.0xtangerine.kumu"
DRY_RUN=1

APP_PATHS=(
  "/Applications/${APP_NAME}.app"
  "${HOME}/Applications/${APP_NAME}.app"
)

USER_DATA_PATHS=(
  "${HOME}/Library/Containers/${BUNDLE_ID}"
  "${HOME}/Library/Application Support/${BUNDLE_ID}"
  "${HOME}/Library/Preferences/${BUNDLE_ID}.plist"
  "${HOME}/Library/Caches/${BUNDLE_ID}"
  "${HOME}/Library/Saved Application State/${BUNDLE_ID}.savedState"
  "${HOME}/Library/HTTPStorages/${BUNDLE_ID}"
  "${HOME}/Library/HTTPStorages/${BUNDLE_ID}.binarycookies"
  "${HOME}/Library/WebKit/${BUNDLE_ID}"
)

log() {
  printf '[uninstall-release] %s\n' "$*"
}

fail() {
  printf '[uninstall-release] error: %s\n' "$*" >&2
  exit 1
}

usage() {
  cat <<EOF
Usage:
  scripts/uninstallRelease.sh          Preview paths that would be removed
  scripts/uninstallRelease.sh --force  Quit and remove the Kumu Release app and local data

This script targets only the Release bundle:
  ${BUNDLE_ID}
EOF
}

for arg in "$@"; do
  case "${arg}" in
    --force)
      DRY_RUN=0
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      fail "unknown argument: ${arg}"
      ;;
  esac
done

assert_safe_path() {
  local path="$1"

  case "${path}" in
    "/Applications/${APP_NAME}.app") ;;
    "${HOME}/Applications/${APP_NAME}.app") ;;
    "${HOME}/Library/Containers/${BUNDLE_ID}") ;;
    "${HOME}/Library/Application Support/${BUNDLE_ID}") ;;
    "${HOME}/Library/Preferences/${BUNDLE_ID}.plist") ;;
    "${HOME}/Library/Caches/${BUNDLE_ID}") ;;
    "${HOME}/Library/Saved Application State/${BUNDLE_ID}.savedState") ;;
    "${HOME}/Library/HTTPStorages/${BUNDLE_ID}") ;;
    "${HOME}/Library/HTTPStorages/${BUNDLE_ID}.binarycookies") ;;
    "${HOME}/Library/WebKit/${BUNDLE_ID}") ;;
    *)
      fail "refusing to remove unexpected path: ${path}"
      ;;
  esac
}

remove_path() {
  local path="$1"
  assert_safe_path "${path}"

  if [[ -e "${path}" || -L "${path}" ]]; then
    if [[ "${DRY_RUN}" -eq 1 ]]; then
      log "Would remove: ${path}"
    else
      if ! rm -rf -- "${path}"; then
        if [[ "${path}" == "${HOME}/Library/Containers/${BUNDLE_ID}" ]]; then
          log "macOS denied deleting the app container directory."
          log "Grant Full Disk Access to the app running this script, then quit/reopen it and retry."
          log "Path: System Settings > Privacy & Security > Full Disk Access"
        fi
        fail "failed to remove: ${path}"
      fi
      log "Removed: ${path}"
    fi
  else
    log "Not found: ${path}"
  fi
}

quit_release_app() {
  if [[ "${DRY_RUN}" -eq 1 ]]; then
    log "Would ask the Release app to quit: ${BUNDLE_ID}"
    return
  fi

  osascript -e "tell application id \"${BUNDLE_ID}\" to quit" >/dev/null 2>&1 || true
  sleep 1

  for app_path in "${APP_PATHS[@]}"; do
    local executable="${app_path}/Contents/MacOS/${APP_NAME}"
    if [[ -x "${executable}" ]]; then
      pkill -f "${executable}" >/dev/null 2>&1 || true
    fi
  done
}

delete_defaults_domain() {
  if [[ "${DRY_RUN}" -eq 1 ]]; then
    log "Would delete UserDefaults domain: ${BUNDLE_ID}"
    return
  fi

  defaults delete "${BUNDLE_ID}" >/dev/null 2>&1 || true
  log "Deleted UserDefaults domain if it existed: ${BUNDLE_ID}"
}

reset_accessibility_permission() {
  if [[ "${DRY_RUN}" -eq 1 ]]; then
    log "Would reset Accessibility permission for: ${BUNDLE_ID}"
    return
  fi

  if ! command -v tccutil >/dev/null 2>&1; then
    log "tccutil not found; remove Accessibility permission manually if needed."
    return
  fi

  if tccutil reset Accessibility "${BUNDLE_ID}" >/dev/null 2>&1; then
    log "Reset Accessibility permission for: ${BUNDLE_ID}"
  else
    log "Could not reset Accessibility permission; remove Kumu manually in System Settings if it remains listed."
  fi
}

if [[ "${DRY_RUN}" -eq 1 ]]; then
  log "Dry run only. Re-run with --force to uninstall Kumu Release."
else
  log "Uninstalling Kumu Release (${BUNDLE_ID})"
fi

quit_release_app
delete_defaults_domain
reset_accessibility_permission

for path in "${APP_PATHS[@]}"; do
  remove_path "${path}"
done

for path in "${USER_DATA_PATHS[@]}"; do
  remove_path "${path}"
done

if [[ "${DRY_RUN}" -eq 1 ]]; then
  log "Dry run complete. Nothing was removed."
else
  log "Uninstall complete."
fi
