#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="Kumu"
SCHEME="Kumu"
CONFIGURATION="${CONFIGURATION:-Debug}"
ARCH="${ARCH:-$(uname -m)}"
DESTINATION="${DESTINATION:-platform=macOS,arch=${ARCH}}"
TMP_DIR="${ROOT_DIR}/tmp"
DERIVED_DATA_DIR="${TMP_DIR}/DerivedData"
RESULT_BUNDLE_PATH="${TMP_DIR}/${APP_NAME}.xcresult"
WORKSPACE_PATH="${ROOT_DIR}/${APP_NAME}.xcworkspace"
BUILT_APP_PATH="${DERIVED_DATA_DIR}/Build/Products/${CONFIGURATION}/${APP_NAME}.app"
PACKAGED_APP_PATH="${TMP_DIR}/${APP_NAME}.app"
RUN_LOG_PATH="${TMP_DIR}/${APP_NAME}.run.log"
BOOTSTRAP_SCRIPT="${ROOT_DIR}/scripts/bootstrapWorktree.sh"

log() {
  printf '[build-run] %s\n' "$*"
}

fail() {
  printf '[build-run] 错误：%s\n' "$*" >&2
  exit 1
}

require_command() {
  command -v "$1" >/dev/null 2>&1 || fail "未找到命令：$1"
}

remove_tmp_path() {
  local path="$1"

  [[ "$path" == "${TMP_DIR}"/* ]] || fail "拒绝删除 tmp 目录外的路径：${path}"
  rm -rf "$path"
}

stop_running_app() {
  local pids

  pids="$(pgrep -x "${APP_NAME}" 2>/dev/null || true)"
  [[ -n "$pids" ]] || return 0

  log "停止正在运行的 ${APP_NAME} 进程：${pids//$'\n'/ }"
  kill $pids >/dev/null 2>&1 || true

  for _ in {1..20}; do
    if ! pgrep -x "${APP_NAME}" >/dev/null 2>&1; then
      return 0
    fi
    sleep 0.2
  done

  log "${APP_NAME} 未及时退出，强制停止"
  kill -9 $pids >/dev/null 2>&1 || true
}

require_command tuist
require_command xcodebuild
require_command ditto
require_command open
require_command pgrep

[[ -x "${BOOTSTRAP_SCRIPT}" ]] || fail "worktree 初始化脚本不可执行：${BOOTSTRAP_SCRIPT}"

mkdir -p "${TMP_DIR}"
remove_tmp_path "${RESULT_BUNDLE_PATH}"
remove_tmp_path "${PACKAGED_APP_PATH}"

stop_running_app

log "准备共享 Tuist 依赖并生成 Xcode 工作区"
"${BOOTSTRAP_SCRIPT}" -- tuist generate --no-open

[[ -d "${WORKSPACE_PATH}" ]] || fail "未找到工作区：${WORKSPACE_PATH}"

log "构建 ${SCHEME} (${CONFIGURATION})，产物目录：${TMP_DIR}"
xcodebuild \
  -workspace "${WORKSPACE_PATH}" \
  -scheme "${SCHEME}" \
  -configuration "${CONFIGURATION}" \
  -destination "${DESTINATION}" \
  -derivedDataPath "${DERIVED_DATA_DIR}" \
  -resultBundlePath "${RESULT_BUNDLE_PATH}" \
  -allowProvisioningUpdates \
  build

[[ -d "${BUILT_APP_PATH}" ]] || fail "未找到构建产物：${BUILT_APP_PATH}"

log "复制应用到 ${PACKAGED_APP_PATH}"
ditto "${BUILT_APP_PATH}" "${PACKAGED_APP_PATH}"

APP_EXECUTABLE="${PACKAGED_APP_PATH}/Contents/MacOS/${APP_NAME}"
[[ -x "${APP_EXECUTABLE}" ]] || fail "应用可执行文件不可运行：${APP_EXECUTABLE}"

log "运行 ${PACKAGED_APP_PATH}"
printf '[build-run] %s\n' "通过 open -n 启动 ${PACKAGED_APP_PATH}" >"${RUN_LOG_PATH}"
/usr/bin/open -n "${PACKAGED_APP_PATH}"

for _ in {1..40}; do
  if pgrep -x "${APP_NAME}" >/dev/null 2>&1; then
    log "${APP_NAME} 已启动"
    exit 0
  fi
  sleep 0.25
done

fail "${APP_NAME} 启动后未检测到运行进程"
