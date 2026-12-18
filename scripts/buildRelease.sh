#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="Kumu"
SCHEME="Kumu"
CONFIGURATION="${CONFIGURATION:-Release}"
ARCH="${ARCH:-$(uname -m)}"
DESTINATION="${DESTINATION:-platform=macOS,arch=${ARCH}}"
TMP_DIR="${ROOT_DIR}/tmp"
DERIVED_DATA_DIR="${KUMU_RELEASE_DERIVED_DATA_DIR:-${TMP_DIR}/ReleaseDerivedData}"
RESULT_BUNDLE_PATH="${TMP_DIR}/${APP_NAME}-Release.xcresult"
WORKSPACE_PATH="${ROOT_DIR}/${APP_NAME}.xcworkspace"
BOOTSTRAP_SCRIPT="${ROOT_DIR}/scripts/bootstrapWorktree.sh"
APP_PATH_FILE="${KUMU_RELEASE_APP_PATH_FILE:-}"

log() {
  printf '[release-build] %s\n' "$*"
}

fail() {
  printf '[release-build] 错误：%s\n' "$*" >&2
  exit 1
}

require_command() {
  command -v "$1" >/dev/null 2>&1 || fail "未找到命令：$1"
}

build_setting() {
  local key="$1"

  xcodebuild \
    -workspace "${WORKSPACE_PATH}" \
    -scheme "${SCHEME}" \
    -configuration "${CONFIGURATION}" \
    -destination "${DESTINATION}" \
    -derivedDataPath "${DERIVED_DATA_DIR}" \
    -showBuildSettings 2>/dev/null \
    | awk -F' = ' -v key="${key}" '$1 ~ "^[[:space:]]*" key "$" { print $2; exit }'
}

remove_tmp_path() {
  local path="$1"

  [[ "$path" == "${TMP_DIR}"/* ]] || fail "拒绝删除 tmp 目录外的路径：${path}"
  rm -rf "$path"
}

require_command tuist
require_command xcodebuild

[[ -x "${BOOTSTRAP_SCRIPT}" ]] || fail "worktree 初始化脚本不可执行：${BOOTSTRAP_SCRIPT}"

mkdir -p "${TMP_DIR}"
remove_tmp_path "${RESULT_BUNDLE_PATH}"

log "准备共享 Tuist 依赖并生成 Xcode 工作区"
"${BOOTSTRAP_SCRIPT}" -- tuist generate --no-open

[[ -d "${WORKSPACE_PATH}" ]] || fail "未找到工作区：${WORKSPACE_PATH}"

log "构建 ${SCHEME} (${CONFIGURATION})，DerivedData：${DERIVED_DATA_DIR}"
xcodebuild \
  -workspace "${WORKSPACE_PATH}" \
  -scheme "${SCHEME}" \
  -configuration "${CONFIGURATION}" \
  -destination "${DESTINATION}" \
  -derivedDataPath "${DERIVED_DATA_DIR}" \
  -resultBundlePath "${RESULT_BUNDLE_PATH}" \
  -allowProvisioningUpdates \
  build

TARGET_BUILD_DIR="$(build_setting TARGET_BUILD_DIR)"
FULL_PRODUCT_NAME="$(build_setting FULL_PRODUCT_NAME)"
APP_PATH="${TARGET_BUILD_DIR}/${FULL_PRODUCT_NAME:-${APP_NAME}.app}"
[[ -d "${APP_PATH}" ]] || fail "未找到 Release app：${APP_PATH}"

if [[ -n "${APP_PATH_FILE}" ]]; then
  mkdir -p "$(dirname "${APP_PATH_FILE}")"
  printf '%s\n' "${APP_PATH}" > "${APP_PATH_FILE}"
fi

log "Release app 已生成：${APP_PATH}"
