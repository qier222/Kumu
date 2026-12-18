#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="Kumu"
BUILD_SCRIPT="${ROOT_DIR}/scripts/buildRelease.sh"
SPARKLE_CONFIGURATION="${KUMU_SPARKLE_CONFIGURATION:-Distribution}"
RELEASE_DERIVED_DATA_DIR="${KUMU_RELEASE_DERIVED_DATA_DIR:-${ROOT_DIR}/tmp/ReleaseDerivedData}"
APP_PATH_OVERRIDE="${KUMU_RELEASE_APP_PATH:-}"
APP_PATH_FILE="${ROOT_DIR}/tmp/${APP_NAME}-SparkleReleaseAppPath.txt"
SPARKLE_DIR="${ROOT_DIR}/dist/sparkle"
UPDATES_DIR="${KUMU_SPARKLE_UPDATES_DIR:-${SPARKLE_DIR}/updates}"
LATEST_DIR="${KUMU_SPARKLE_LATEST_DIR:-${SPARKLE_DIR}/latest}"
NOTARIZATION_DIR="${KUMU_NOTARIZATION_DIR:-${SPARKLE_DIR}/notarization}"
APPCAST_NAME="${KUMU_SPARKLE_APPCAST_NAME:-appcast.xml}"
RELEASE_TARGET="${KUMU_RELEASE_TARGET:-github}"
GITHUB_REPO="${KUMU_GITHUB_REPO:-qier222/Kumu}"
R2_BUCKET="kumu-updates"
R2_PREFIX="${KUMU_R2_PREFIX:-}"
SPARKLE_KEY_ACCOUNT="${SPARKLE_KEY_ACCOUNT:-0xtangerine-kumu}"
DEFAULT_SPARKLE_ED_KEY_FILE="${SPARKLE_DIR}/keys/${SPARKLE_KEY_ACCOUNT}-ed25519-private-key.txt"
LATEST_ARCHIVE_NAME="${KUMU_SPARKLE_LATEST_ARCHIVE_NAME:-${APP_NAME}-latest.zip}"
NOTARIZATION_METHOD="${KUMU_NOTARIZATION_METHOD:-auto}"
NOTARIZATION_TIMEOUT="${KUMU_NOTARIZATION_TIMEOUT:-30m}"
NOTARIZATION_POLL_INTERVAL="${KUMU_NOTARIZATION_POLL_INTERVAL:-15s}"
DEFAULT_NOTARYTOOL_PROFILE="kumu-notarytool"
SPARKLE_TOOLS_VERSION="${SPARKLE_TOOLS_VERSION:-2.9.3}"
SPARKLE_TOOLS_SHA256="${SPARKLE_TOOLS_SHA256:-74a07da821f92b79310009954c0e15f350173374a3abe39095b4fc5096916be6}"
SPARKLE_TOOLS_DIR="${KUMU_SPARKLE_TOOLS_DIR:-${SPARKLE_DIR}/tools/Sparkle-${SPARKLE_TOOLS_VERSION}}"
WRANGLER_CMD=()
NOTARYTOOL_ARGS=()

log() {
  printf '[sparkle-release] %s\n' "$*"
}

fail() {
  printf '[sparkle-release] 错误：%s\n' "$*" >&2
  exit 1
}

require_command() {
  command -v "$1" >/dev/null 2>&1 || fail "未找到命令：$1"
}

is_truthy() {
  case "${1:-}" in
    1|true|TRUE|yes|YES|y|Y)
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

plist_value() {
  /usr/libexec/PlistBuddy -c "Print :$1" "$2" 2>/dev/null || true
}

resolve_generate_appcast() {
  if [[ -n "${SPARKLE_GENERATE_APPCAST:-}" ]]; then
    [[ -x "${SPARKLE_GENERATE_APPCAST}" ]] || fail "SPARKLE_GENERATE_APPCAST 不可执行：${SPARKLE_GENERATE_APPCAST}"
    printf '%s\n' "${SPARKLE_GENERATE_APPCAST}"
    return
  fi

  if [[ -n "${SPARKLE_BIN_DIR:-}" && -x "${SPARKLE_BIN_DIR}/generate_appcast" ]]; then
    printf '%s\n' "${SPARKLE_BIN_DIR}/generate_appcast"
    return
  fi

  local candidate
  candidate="$(find "${ROOT_DIR}/Tuist/.build" -path '*/bin/generate_appcast' -type f -perm -111 -print -quit 2>/dev/null || true)"
  if [[ -n "${candidate}" ]]; then
    printf '%s\n' "${candidate}"
    return
  fi

  download_sparkle_tools
  if [[ -x "${SPARKLE_TOOLS_DIR}/bin/generate_appcast" ]]; then
    printf '%s\n' "${SPARKLE_TOOLS_DIR}/bin/generate_appcast"
    return
  fi

  fail "未找到 Sparkle generate_appcast。设置 SPARKLE_BIN_DIR=/path/to/Sparkle/bin 或 SPARKLE_GENERATE_APPCAST=/path/to/generate_appcast"
}

download_sparkle_tools() {
  local archive_path="${SPARKLE_DIR}/tools/Sparkle-${SPARKLE_TOOLS_VERSION}.tar.xz"
  local url="https://github.com/sparkle-project/Sparkle/releases/download/${SPARKLE_TOOLS_VERSION}/Sparkle-${SPARKLE_TOOLS_VERSION}.tar.xz"
  local actual_sha256

  if [[ -x "${SPARKLE_TOOLS_DIR}/bin/generate_appcast" ]]; then
    return
  fi

  require_command curl
  require_command awk
  require_command shasum
  require_command tar

  mkdir -p "$(dirname "${archive_path}")"

  if [[ ! -f "${archive_path}" ]]; then
    log "下载 Sparkle tools：${url}"
    curl -L "${url}" -o "${archive_path}"
  fi

  if [[ -n "${SPARKLE_TOOLS_SHA256}" ]]; then
    actual_sha256="$(shasum -a 256 "${archive_path}" | awk '{print $1}')"
    [[ "${actual_sha256}" == "${SPARKLE_TOOLS_SHA256}" ]] \
      || fail "Sparkle tools sha256 不匹配：${actual_sha256}"
  fi

  rm -rf "${SPARKLE_TOOLS_DIR}"
  mkdir -p "${SPARKLE_TOOLS_DIR}"
  tar -xJf "${archive_path}" -C "${SPARKLE_TOOLS_DIR}" --strip-components=1
}

resolve_wrangler() {
  if [[ -n "${WRANGLER_BIN:-}" ]]; then
    WRANGLER_CMD=("${WRANGLER_BIN}")
    return
  fi

  if command -v wrangler >/dev/null 2>&1; then
    WRANGLER_CMD=(wrangler)
    return
  fi

  if command -v npx >/dev/null 2>&1; then
    WRANGLER_CMD=(npx -y wrangler@latest)
    return
  fi

  fail "未找到 wrangler 或 npx"
}

upload_file() {
  local file="$1"
  local relative_path="$2"
  local key
  local cache_control

  key="${R2_PREFIX%/}/${relative_path}"
  key="${key#/}"

  case "${relative_path}" in
    "${LATEST_ARCHIVE_NAME}")
      cache_control="no-store, max-age=0"
      ;;
    "${APPCAST_NAME}"|*.xml|*.html|*.md|*.txt)
      cache_control="public, max-age=60"
      ;;
    *)
      cache_control="public, max-age=31536000, immutable"
      ;;
  esac

  log "上传 ${relative_path} -> r2://${R2_BUCKET}/${key}"
  "${WRANGLER_CMD[@]}" r2 object put "${R2_BUCKET}/${key}" \
    --file "${file}" \
    --cache-control "${cache_control}" \
    --remote
}

keychain_profile_exists() {
  local profile="$1"

  [[ -n "${profile}" ]] || return 1
  command -v security >/dev/null 2>&1 || return 1
  security find-generic-password -s com.apple.gke.notary.tool -a "${profile}" >/dev/null 2>&1
}

configure_notarytool_args() {
  local explicit_profile="${KUMU_NOTARYTOOL_PROFILE:-${NOTARYTOOL_PROFILE:-}}"
  local profile="${explicit_profile:-${DEFAULT_NOTARYTOOL_PROFILE}}"
  local key_path="${KUMU_NOTARY_KEY_PATH:-${KUMU_NOTARY_PRIVATE_KEY_PATH:-${ASC_PRIVATE_KEY_PATH:-${APP_STORE_CONNECT_API_KEY_PATH:-}}}}"
  local key_id="${KUMU_NOTARY_KEY_ID:-${ASC_KEY_ID:-${APP_STORE_CONNECT_API_KEY_ID:-}}}"
  local issuer_id="${KUMU_NOTARY_ISSUER_ID:-${ASC_ISSUER_ID:-${APP_STORE_CONNECT_API_ISSUER_ID:-}}}"
  local apple_id="${KUMU_NOTARY_APPLE_ID:-${NOTARYTOOL_APPLE_ID:-}}"
  local team_id="${KUMU_NOTARY_TEAM_ID:-${NOTARYTOOL_TEAM_ID:-}}"
  local password="${KUMU_NOTARY_PASSWORD:-${NOTARYTOOL_PASSWORD:-}}"

  NOTARYTOOL_ARGS=()

  if [[ -n "${explicit_profile}" ]]; then
    NOTARYTOOL_ARGS=(--keychain-profile "${explicit_profile}")
    return 0
  fi

  if [[ -n "${key_path}" || -n "${key_id}" || -n "${issuer_id}" ]]; then
    [[ -n "${key_path}" ]] || fail "设置了 notary API key 信息，但缺少 KUMU_NOTARY_KEY_PATH 或 ASC_PRIVATE_KEY_PATH"
    [[ -n "${key_id}" ]] || fail "设置了 notary API key 信息，但缺少 KUMU_NOTARY_KEY_ID 或 ASC_KEY_ID"
    [[ -f "${key_path}" ]] || fail "notary API key 文件不存在：${key_path}"
    NOTARYTOOL_ARGS=(--key "${key_path}" --key-id "${key_id}")
    if [[ -n "${issuer_id}" ]]; then
      NOTARYTOOL_ARGS+=(--issuer "${issuer_id}")
    fi
    return 0
  fi

  if [[ -n "${apple_id}" || -n "${team_id}" || -n "${password}" ]]; then
    [[ -n "${apple_id}" ]] || fail "设置了 Apple ID notary 信息，但缺少 KUMU_NOTARY_APPLE_ID"
    [[ -n "${team_id}" ]] || fail "设置了 Apple ID notary 信息，但缺少 KUMU_NOTARY_TEAM_ID"
    NOTARYTOOL_ARGS=(--apple-id "${apple_id}" --team-id "${team_id}")
    if [[ -n "${password}" ]]; then
      NOTARYTOOL_ARGS+=(--password "${password}")
    fi
    return 0
  fi

  if keychain_profile_exists "${profile}"; then
    NOTARYTOOL_ARGS=(--keychain-profile "${profile}")
    return 0
  fi

  return 1
}

asc_has_credentials() {
  local status

  command -v asc >/dev/null 2>&1 || return 1
  status="$(asc auth status --output json 2>/dev/null || true)"
  grep -q '"keyId"' <<<"${status}"
}

resolve_developer_id_identity() {
  local configured_identity="${KUMU_DEVELOPER_ID_IDENTITY:-}"
  local team_id
  local identity

  if [[ -n "${configured_identity}" ]]; then
    printf '%s\n' "${configured_identity}"
    return
  fi

  team_id="$(codesign -dvvv "${APP_PATH}" 2>&1 | awk -F= '/^TeamIdentifier=/ { print $2; exit }')"
  [[ -n "${team_id}" ]] || fail "无法从 Release app 解析 TeamIdentifier"

  identity="$(security find-identity -v -p codesigning 2>/dev/null \
    | awk -F'"' -v team_id="(${team_id})" '$2 ~ /^Developer ID Application:/ && index($2, team_id) > 0 { print $2; exit }')"
  [[ -n "${identity}" ]] || fail "未找到 Team ${team_id} 对应的 Developer ID Application 证书"

  printf '%s\n' "${identity}"
}

sign_for_notarization() {
  local identity="$1"
  local path="$2"
  local label="${path#"${APP_PATH}/"}"

  [[ -e "${path}" ]] || return

  log "重签名 ${label}"
  /usr/bin/codesign \
    --force \
    --sign "${identity}" \
    --timestamp \
    --options runtime \
    "${path}"
}

prepare_app_for_notarization() {
  local identity
  local sparkle_framework="${APP_PATH}/Contents/Frameworks/Sparkle.framework"
  local sparkle_version="${sparkle_framework}/Versions/Current"

  identity="$(resolve_developer_id_identity)"
  if [[ ! -d "${sparkle_version}" ]]; then
    sparkle_version="${sparkle_framework}/Versions/B"
  fi

  sign_for_notarization "${identity}" "${sparkle_version}/XPCServices/Downloader.xpc"
  sign_for_notarization "${identity}" "${sparkle_version}/XPCServices/Installer.xpc"
  sign_for_notarization "${identity}" "${sparkle_version}/Updater.app"
  sign_for_notarization "${identity}" "${sparkle_version}/Autoupdate"
  sign_for_notarization "${identity}" "${APP_PATH}/Contents/Resources/ffmpeg"
  sign_for_notarization "${identity}" "${sparkle_framework}"
  sign_for_notarization "${identity}" "${APP_PATH}"
}

notarization_setup_error() {
  fail "未找到 notarization 凭据。任选其一：1) 运行 xcrun notarytool store-credentials ${DEFAULT_NOTARYTOOL_PROFILE} --key /path/to/AuthKey_XXXX.p8 --key-id XXXX --issuer <issuer-uuid>；2) 设置 KUMU_NOTARY_KEY_PATH/KUMU_NOTARY_KEY_ID/KUMU_NOTARY_ISSUER_ID；3) 运行 asc auth login；临时本地测试可设置 KUMU_SKIP_NOTARIZATION=1"
}

verify_distribution_signature() {
  local signature_details
  local entitlements

  require_command codesign
  signature_details="$(codesign -dvvv "${APP_PATH}" 2>&1 || true)"
  entitlements="$(codesign -d --entitlements :- "${APP_PATH}" 2>/dev/null || true)"

  grep -q "Authority=Developer ID Application" <<<"${signature_details}" \
    || fail "Release app 不是 Developer ID Application 签名，无法用于站外分发 notarization"
  grep -q "Runtime Version=" <<<"${signature_details}" \
    || fail "Release app 未启用 hardened runtime，无法用于 notarization"
  grep -q "^Timestamp=" <<<"${signature_details}" \
    || fail "Developer ID 签名缺少 secure timestamp。请确认 Distribution 配置的 OTHER_CODE_SIGN_FLAGS=--timestamp 已生效"
  ! grep -q "com.apple.security.get-task-allow" <<<"${entitlements}" \
    || fail "Release app 仍包含 com.apple.security.get-task-allow entitlement，无法用于 notarization"

  codesign --verify --strict --deep --verbose=2 "${APP_PATH}"
}

notarize_with_notarytool() {
  require_command xcrun

  configure_notarytool_args || notarization_setup_error
  log "提交 Apple notarization（notarytool）"
  xcrun notarytool submit "${NOTARIZATION_ARCHIVE_PATH}" \
    "${NOTARYTOOL_ARGS[@]}" \
    --wait \
    --timeout "${NOTARIZATION_TIMEOUT}"
}

notarize_with_asc() {
  require_command asc

  asc_has_credentials || notarization_setup_error
  log "提交 Apple notarization（asc）"
  asc notarization submit \
    --file "${NOTARIZATION_ARCHIVE_PATH}" \
    --wait \
    --poll-interval "${NOTARIZATION_POLL_INTERVAL}" \
    --timeout "${NOTARIZATION_TIMEOUT}" \
    --output json
}

run_notarization() {
  local method="${NOTARIZATION_METHOD}"

  if is_truthy "${KUMU_SKIP_NOTARIZATION:-0}"; then
    log "跳过 Apple notarization（KUMU_SKIP_NOTARIZATION=1）"
    return
  fi

  require_command xcrun
  NOTARIZATION_ARCHIVE_PATH="${NOTARIZATION_DIR}/${APP_NAME}-${MARKETING_VERSION}-${BUILD_NUMBER}-notarization.zip"

  prepare_app_for_notarization
  verify_distribution_signature

  mkdir -p "${NOTARIZATION_DIR}"
  rm -f "${NOTARIZATION_ARCHIVE_PATH}"
  log "创建 notarization archive：${NOTARIZATION_ARCHIVE_PATH}"
  ditto -c -k --sequesterRsrc --keepParent "${APP_PATH}" "${NOTARIZATION_ARCHIVE_PATH}"

  case "${method}" in
    auto)
      if configure_notarytool_args; then
        log "提交 Apple notarization（notarytool）"
        xcrun notarytool submit "${NOTARIZATION_ARCHIVE_PATH}" \
          "${NOTARYTOOL_ARGS[@]}" \
          --wait \
          --timeout "${NOTARIZATION_TIMEOUT}"
      elif asc_has_credentials; then
        notarize_with_asc
      else
        notarization_setup_error
      fi
      ;;
    notarytool)
      notarize_with_notarytool
      ;;
    asc)
      notarize_with_asc
      ;;
    *)
      fail "KUMU_NOTARIZATION_METHOD 只支持 auto、notarytool 或 asc，当前为：${method}"
      ;;
  esac

  log "staple notarization ticket"
  xcrun stapler staple "${APP_PATH}"
  xcrun stapler validate "${APP_PATH}"
  codesign --verify --strict --deep --verbose=2 "${APP_PATH}"
}

require_command ditto
require_command find

[[ -x "${BUILD_SCRIPT}" ]] || fail "Release build 脚本不可执行：${BUILD_SCRIPT}"

GENERATE_APPCAST="$(resolve_generate_appcast)"
case "${RELEASE_TARGET}" in
  github)
    require_command gh
    ;;
  r2)
    resolve_wrangler
    ;;
  local)
    ;;
  *)
    fail "KUMU_RELEASE_TARGET 只支持 github、local 或 r2，当前为：${RELEASE_TARGET}"
    ;;
esac

log "构建 ${SPARKLE_CONFIGURATION} app"
rm -f "${APP_PATH_FILE}"
CONFIGURATION="${SPARKLE_CONFIGURATION}" KUMU_RELEASE_APP_PATH_FILE="${APP_PATH_FILE}" "${BUILD_SCRIPT}"

if [[ -n "${APP_PATH_OVERRIDE}" ]]; then
  APP_PATH="${APP_PATH_OVERRIDE}"
elif [[ -f "${APP_PATH_FILE}" ]]; then
  APP_PATH="$(<"${APP_PATH_FILE}")"
else
  APP_PATH="${RELEASE_DERIVED_DATA_DIR}/Build/Products/${SPARKLE_CONFIGURATION}/${APP_NAME}.app"
fi

[[ -d "${APP_PATH}" ]] || fail "未找到 Release app：${APP_PATH}"

INFO_PLIST="${APP_PATH}/Contents/Info.plist"
MARKETING_VERSION="$(plist_value CFBundleShortVersionString "${INFO_PLIST}")"
BUILD_NUMBER="$(plist_value CFBundleVersion "${INFO_PLIST}")"
FEED_URL="$(plist_value SUFeedURL "${INFO_PLIST}")"
PUBLIC_ED_KEY="$(plist_value SUPublicEDKey "${INFO_PLIST}")"

[[ -n "${MARKETING_VERSION}" ]] || fail "Info.plist 缺少 CFBundleShortVersionString"
[[ -n "${BUILD_NUMBER}" ]] || fail "Info.plist 缺少 CFBundleVersion"
[[ "${FEED_URL}" == https://* ]] || fail "SUFeedURL 必须是 https URL，当前为：${FEED_URL:-<empty>}"
[[ -n "${PUBLIC_ED_KEY}" && "${PUBLIC_ED_KEY}" != *'$('* && "${PUBLIC_ED_KEY}" != "paste_public_key_from_generate_keys" ]] \
  || fail "SUPublicEDKey 未配置。复制 Configs/Sparkle.local.xcconfig.example 到 Configs/Sparkle.local.xcconfig 并填入 Sparkle public key"

mkdir -p "${UPDATES_DIR}"

ARCHIVE_NAME="${APP_NAME}-${MARKETING_VERSION}-${BUILD_NUMBER}.zip"
ARCHIVE_PATH="${UPDATES_DIR}/${ARCHIVE_NAME}"
CHECKSUM_PATH="${ARCHIVE_PATH}.sha256"
LATEST_ARCHIVE_PATH="${LATEST_DIR}/${LATEST_ARCHIVE_NAME}"
RELEASE_NOTES_FILE="${KUMU_RELEASE_NOTES_FILE:-}"
RELEASE_TAG="${KUMU_RELEASE_TAG:-v${MARKETING_VERSION}}"
if [[ -n "${KUMU_SPARKLE_DOWNLOAD_URL_PREFIX:-}" ]]; then
  DOWNLOAD_URL_PREFIX="${KUMU_SPARKLE_DOWNLOAD_URL_PREFIX}"
elif [[ "${RELEASE_TARGET}" == "github" ]]; then
  DOWNLOAD_URL_PREFIX="https://github.com/${GITHUB_REPO}/releases/download/${RELEASE_TAG}/"
else
  DOWNLOAD_URL_PREFIX="${FEED_URL%/*}/"
fi
DOWNLOAD_URL_PREFIX="${DOWNLOAD_URL_PREFIX%/}/"
APPCAST_PATH="${UPDATES_DIR}/${APPCAST_NAME}"

run_notarization

log "创建 Sparkle update archive：${ARCHIVE_PATH}"
rm -f "${ARCHIVE_PATH}" "${CHECKSUM_PATH}"
ditto -c -k --sequesterRsrc --keepParent "${APP_PATH}" "${ARCHIVE_PATH}"
(cd "${UPDATES_DIR}" && shasum -a 256 "${ARCHIVE_NAME}" > "${ARCHIVE_NAME}.sha256")

if [[ -n "${RELEASE_NOTES_FILE}" ]]; then
  [[ -f "${RELEASE_NOTES_FILE}" ]] || fail "KUMU_RELEASE_NOTES_FILE 不存在：${RELEASE_NOTES_FILE}"
  case "${RELEASE_NOTES_FILE}" in
    *.html|*.md|*.txt)
      cp "${RELEASE_NOTES_FILE}" "${UPDATES_DIR}/${ARCHIVE_NAME%.*}.${RELEASE_NOTES_FILE##*.}"
      ;;
    *)
      fail "release notes 只支持 .html、.md 或 .txt：${RELEASE_NOTES_FILE}"
      ;;
  esac
fi

PRODUCT_LINK="${KUMU_PRODUCT_URL:-https://github.com/${GITHUB_REPO}/releases/tag/${RELEASE_TAG}}"
APPCAST_ARGS=(
  --download-url-prefix "${DOWNLOAD_URL_PREFIX}"
  --link "${PRODUCT_LINK}"
  --maximum-versions "${KUMU_SPARKLE_MAXIMUM_VERSIONS:-6}"
  -o "${APPCAST_PATH}"
)

log "生成 Sparkle appcast：${APPCAST_PATH}"
if [[ -n "${SPARKLE_PRIVATE_KEY:-}" ]]; then
  printf '%s' "${SPARKLE_PRIVATE_KEY}" | "${GENERATE_APPCAST}" "${APPCAST_ARGS[@]}" --ed-key-file - "${UPDATES_DIR}"
elif [[ -n "${SPARKLE_ED_KEY_FILE:-}" ]]; then
  "${GENERATE_APPCAST}" "${APPCAST_ARGS[@]}" --ed-key-file "${SPARKLE_ED_KEY_FILE}" "${UPDATES_DIR}"
elif [[ -f "${DEFAULT_SPARKLE_ED_KEY_FILE}" ]]; then
  "${GENERATE_APPCAST}" "${APPCAST_ARGS[@]}" --ed-key-file "${DEFAULT_SPARKLE_ED_KEY_FILE}" "${UPDATES_DIR}"
else
  "${GENERATE_APPCAST}" "${APPCAST_ARGS[@]}" --account "${SPARKLE_KEY_ACCOUNT}" "${UPDATES_DIR}"
fi

[[ -f "${APPCAST_PATH}" ]] || fail "generate_appcast 未生成 ${APPCAST_PATH}"

if [[ "${RELEASE_TARGET}" == "github" ]]; then
  log "发布到 GitHub Release：${GITHUB_REPO} (${RELEASE_TAG})"
  ASSETS=("${ARCHIVE_PATH}" "${CHECKSUM_PATH}" "${APPCAST_PATH}")
  if gh release view "${RELEASE_TAG}" --repo "${GITHUB_REPO}" >/dev/null 2>&1; then
    gh release upload "${RELEASE_TAG}" "${ASSETS[@]}" --repo "${GITHUB_REPO}" --clobber
  else
    GH_CREATE_ARGS=(
      "${RELEASE_TAG}"
      "${ASSETS[@]}"
      --repo "${GITHUB_REPO}"
      --title "${APP_NAME} ${RELEASE_TAG}"
      --generate-notes
    )
    if [[ "${RELEASE_TAG}" == *-* ]]; then
      GH_CREATE_ARGS+=(--prerelease)
    fi
    gh release create "${GH_CREATE_ARGS[@]}"
  fi
elif [[ "${RELEASE_TARGET}" == "r2" ]]; then
  log "创建 latest 下载别名：${LATEST_ARCHIVE_PATH}"
  mkdir -p "${LATEST_DIR}"
  rm -f "${LATEST_ARCHIVE_PATH}"
  cp "${ARCHIVE_PATH}" "${LATEST_ARCHIVE_PATH}"

  log "上传 appcast、archives 和 delta updates 到 Cloudflare R2"
  while IFS= read -r -d '' file; do
    relative_path="${file#"${UPDATES_DIR}/"}"
    [[ "${relative_path}" == old_updates/* ]] && continue
    upload_file "${file}" "${relative_path}"
  done < <(find "${UPDATES_DIR}" -type f -print0)
  upload_file "${LATEST_ARCHIVE_PATH}" "${LATEST_ARCHIVE_NAME}"
else
  log "本地打包模式（KUMU_RELEASE_TARGET=local），跳过上传。产物目录：${UPDATES_DIR}"
fi

log "完成。Feed URL：${FEED_URL}"
