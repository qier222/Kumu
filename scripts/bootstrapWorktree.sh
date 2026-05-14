#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TUIST_DIR="${ROOT_DIR}/Tuist"
LOCAL_BUILD_DIR="${TUIST_DIR}/.build"
PACKAGE_FILE="${TUIST_DIR}/Package.swift"
RESOLVED_FILE="${TUIST_DIR}/Package.resolved"
SHARED_DIR_NAME="${KUMU_SHARED_TUIST_BUILD_DIR_NAME:-kumu-tuist-build}"
LOCK_WAIT_SECONDS="${KUMU_TUIST_INSTALL_LOCK_WAIT_SECONDS:-120}"
LOCK_STALE_SECONDS="${KUMU_TUIST_INSTALL_LOCK_STALE_SECONDS:-600}"
LOCK_HELD=0

log() {
  printf '[bootstrap] %s\n' "$*"
}

fail() {
  printf '[bootstrap] 错误：%s\n' "$*" >&2
  exit 1
}

require_command() {
  command -v "$1" >/dev/null 2>&1 || fail "未找到命令：$1"
}

dependency_key() {
  {
    printf 'Package.swift %s\n' "$(shasum -a 256 < "${PACKAGE_FILE}" | awk '{print $1}')"
    if [[ -f "${RESOLVED_FILE}" ]]; then
      printf 'Package.resolved %s\n' "$(shasum -a 256 < "${RESOLVED_FILE}" | awk '{print $1}')"
    else
      printf 'Package.resolved missing\n'
    fi
  } | shasum -a 256 | awk '{print $1}'
}

remove_local_build_dir() {
  [[ "${LOCAL_BUILD_DIR}" == "${ROOT_DIR}/Tuist/.build" ]] || fail "拒绝删除异常路径：${LOCAL_BUILD_DIR}"
  rm -rf "${LOCAL_BUILD_DIR}"
}

shared_build_dir_is_missing_or_empty() {
  [[ ! -e "${SHARED_BUILD_DIR}" ]] || \
    ([[ -d "${SHARED_BUILD_DIR}" ]] && [[ -z "$(find "${SHARED_BUILD_DIR}" -mindepth 1 -maxdepth 1 -print -quit)" ]])
}

resolve_local_build_link_target() {
  local link_target
  local link_dir

  link_target="$(readlink "${LOCAL_BUILD_DIR}")"
  if [[ "${link_target}" == /* ]]; then
    printf '%s\n' "${link_target}"
    return
  fi

  link_dir="$(cd "$(dirname "${LOCAL_BUILD_DIR}")" && pwd)"
  printf '%s\n' "$(cd "${link_dir}/$(dirname "${link_target}")" && pwd -P)/$(basename "${link_target}")"
}

lock_started_at() {
  if [[ -f "${LOCK_DIR}/started_at" ]]; then
    cat "${LOCK_DIR}/started_at"
    return
  fi

  stat -f %m "${LOCK_DIR}" 2>/dev/null || printf '0\n'
}

lock_is_stale() {
  local host=""
  local pid=""
  local started_at
  local now

  [[ -d "${LOCK_DIR}" ]] || return 1

  [[ -f "${LOCK_DIR}/host" ]] && host="$(cat "${LOCK_DIR}/host")"
  [[ -f "${LOCK_DIR}/pid" ]] && pid="$(cat "${LOCK_DIR}/pid")"

  if [[ "${host}" == "$(hostname)" && "${pid}" =~ ^[0-9]+$ ]]; then
    kill -0 "${pid}" 2>/dev/null && return 1
    return 0
  fi

  started_at="$(lock_started_at)"
  [[ "${started_at}" =~ ^[0-9]+$ ]] || return 1

  now="$(date +%s)"
  (( now - started_at >= LOCK_STALE_SECONDS ))
}

release_lock() {
  if (( LOCK_HELD == 0 )); then
    return
  fi

  rm -rf "${LOCK_DIR}"
  LOCK_HELD=0
  trap - EXIT
}

acquire_lock() {
  local waited=0

  mkdir -p "${SHARED_BUILD_ROOT}"

  while ! mkdir "${LOCK_DIR}" 2>/dev/null; do
    if [[ ! -d "${LOCK_DIR}" ]]; then
      fail "无法创建 Tuist 依赖安装锁：${LOCK_DIR}"
    fi

    if lock_is_stale; then
      log "清理过期 Tuist 依赖安装锁：${LOCK_DIR}"
      rm -rf "${LOCK_DIR}"
      continue
    fi

    if (( waited >= LOCK_WAIT_SECONDS )); then
      fail "等待依赖安装锁超时：${LOCK_DIR}"
    fi

    if (( waited == 0 )); then
      log "等待其他 worktree 完成 Tuist 依赖安装"
    fi

    sleep 1
    waited=$((waited + 1))
  done

  LOCK_HELD=1
  printf '%s\n' "$(hostname)" > "${LOCK_DIR}/host"
  printf '%s\n' "$$" > "${LOCK_DIR}/pid"
  date +%s > "${LOCK_DIR}/started_at"
  trap release_lock EXIT
}

link_shared_build_dir() {
  local existing_link_target=""

  if [[ -L "${LOCAL_BUILD_DIR}" ]]; then
    existing_link_target="$(resolve_local_build_link_target)"
    rm "${LOCAL_BUILD_DIR}"
  fi

  if [[ -n "${existing_link_target}" && "${existing_link_target}" != "${SHARED_BUILD_DIR}" && -d "${existing_link_target}" ]]; then
    if shared_build_dir_is_missing_or_empty; then
      rm -rf "${SHARED_BUILD_DIR}"
      log "迁移已有共享 Tuist/.build 到稳定依赖目录"
      mv "${existing_link_target}" "${SHARED_BUILD_DIR}"
    fi
  fi

  if [[ -e "${LOCAL_BUILD_DIR}" ]]; then
    if shared_build_dir_is_missing_or_empty; then
      rm -rf "${SHARED_BUILD_DIR}"
      log "迁移当前 worktree 的 Tuist/.build 到共享目录"
      mv "${LOCAL_BUILD_DIR}" "${SHARED_BUILD_DIR}"
    else
      remove_local_build_dir
    fi
  fi

  mkdir -p "${SHARED_BUILD_DIR}"
  ln -s "${SHARED_BUILD_DIR}" "${LOCAL_BUILD_DIR}"
}

install_is_complete() {
  [[ -f "${INSTALL_STAMP}" ]] \
    && [[ -f "${SHARED_BUILD_DIR}/workspace-state.json" ]] \
    && [[ "$(cat "${INSTALL_STAMP}")" == "${DEPENDENCY_KEY}" ]]
}

require_command git
require_command shasum
require_command awk
require_command tuist

[[ -f "${PACKAGE_FILE}" ]] || fail "未找到 ${PACKAGE_FILE}"

BOOTSTRAPPED_COMMAND=()
if (( $# > 0 )); then
  [[ "$1" == "--" ]] || fail "用法：$0 [-- command args...]"
  shift
  (( $# > 0 )) || fail "-- 后需要提供要执行的命令"
  BOOTSTRAPPED_COMMAND=("$@")
fi

COMMON_GIT_DIR="$(git -C "${ROOT_DIR}" rev-parse --path-format=absolute --git-common-dir)"
DEPENDENCY_KEY="$(dependency_key)"
SHARED_BUILD_ROOT="${COMMON_GIT_DIR}/${SHARED_DIR_NAME}"
SHARED_BUILD_DIR="${SHARED_BUILD_ROOT}/${DEPENDENCY_KEY}"
LOCK_DIR="${SHARED_BUILD_DIR}.lock"
INSTALL_STAMP="${SHARED_BUILD_DIR}/.kumu-install-complete"

acquire_lock
link_shared_build_dir

if install_is_complete; then
  log "复用共享 Tuist 依赖：${SHARED_BUILD_DIR}"
else
  log "安装共享 Tuist 外部依赖：${SHARED_BUILD_DIR}"
  (
    cd "${ROOT_DIR}"
    tuist install
  )
  printf '%s\n' "${DEPENDENCY_KEY}" > "${INSTALL_STAMP}"
fi

release_lock

if (( ${#BOOTSTRAPPED_COMMAND[@]} > 0 )); then
  log "执行：${BOOTSTRAPPED_COMMAND[*]}"
  (
    cd "${ROOT_DIR}"
    "${BOOTSTRAPPED_COMMAND[@]}"
  )
fi

log "当前 worktree 已链接 Tuist/.build -> ${SHARED_BUILD_DIR}"
