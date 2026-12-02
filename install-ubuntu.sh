#!/usr/bin/env bash
# ALTOVPN-WG Ubuntu 22.04 / 24.04 Installer Bootstrap Script (amd64 & arm64)
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/altoglobal-gif/ALTOVPN-WG-UPDATES/main/install-ubuntu.sh | bash
# Optional environment variables:
#   ALTOVPN_CHANNEL=auto|stable|beta|alpha   (default: auto -> stable -> beta -> alpha)

set -euo pipefail

if [[ "$(uname -s)" != "Linux" ]]; then
  echo "ERROR: install-ubuntu.sh must be run on Ubuntu / Debian Linux." >&2
  exit 1
fi

if ! command -v apt-get >/dev/null 2>&1 || ! command -v dpkg >/dev/null 2>&1; then
  echo "ERROR: apt-get and dpkg are required (Ubuntu 22.04 LTS or 24.04 LTS recommended)." >&2
  exit 1
fi

RAW_ARCH="$(dpkg --print-architecture 2>/dev/null || uname -m)"
case "$RAW_ARCH" in
  amd64|x86_64)
    DEB_ARCH="amd64"
    ;;
  arm64|aarch64)
    DEB_ARCH="arm64"
    ;;
  *)
    echo "ERROR: Unsupported Ubuntu architecture: $RAW_ARCH (expected amd64 or arm64)." >&2
    exit 1
    ;;
esac

CHANNEL="$(printf '%s' "${ALTOVPN_CHANNEL:-auto}" | tr '[:upper:]' '[:lower:]')"
BASE_RAW="https://raw.githubusercontent.com/altoglobal-gif/ALTOVPN-WG-UPDATES"

WORK_DIR="$(mktemp -d /tmp/altovpn-wg-ubuntu.XXXXXX)"
chmod 0755 "$WORK_DIR"
cleanup() {
  rm -rf "$WORK_DIR"
}
trap cleanup EXIT

MANIFEST_FILE="$WORK_DIR/manifest.json"
SELECTED_CHANNEL=""

fetch_manifest() {
  local ch="$1"
  local api_url=""
  local raw_url=""
  case "$ch" in
    stable)
      api_url="https://api.github.com/repos/altoglobal-gif/ALTOVPN-WG-UPDATES/contents/ubuntu-stable.json?ref=main"
      raw_url="$BASE_RAW/main/ubuntu-stable.json"
      ;;
    beta)
      api_url="https://api.github.com/repos/altoglobal-gif/ALTOVPN-WG-UPDATES/contents/ubuntu-beta.json?ref=beta"
      raw_url="$BASE_RAW/beta/ubuntu-beta.json"
      ;;
    alpha)
      api_url="https://api.github.com/repos/altoglobal-gif/ALTOVPN-WG-UPDATES/contents/ubuntu-alpha.json?ref=main"
      raw_url="$BASE_RAW/main/ubuntu-alpha.json"
      ;;
    *) return 1 ;;
  esac
  if curl -fsSL -H "Accept: application/vnd.github.raw" -H "User-Agent: ALTOVPN-Installer" "$api_url" -o "$MANIFEST_FILE" 2>/dev/null \
     || curl -fsSL "$raw_url" -o "$MANIFEST_FILE" 2>/dev/null; then
    SELECTED_CHANNEL="$ch"
    return 0
  fi
  return 1
}

if [[ "$CHANNEL" == "auto" ]]; then
  fetch_manifest "stable" || fetch_manifest "beta" || fetch_manifest "alpha" || {
    echo "ERROR: Could not locate an Ubuntu release manifest in ALTOVPN-WG-UPDATES." >&2
    exit 1
  }
else
  fetch_manifest "$CHANNEL" || {
    echo "ERROR: Could not fetch Ubuntu '$CHANNEL' manifest from ALTOVPN-WG-UPDATES." >&2
    exit 1
  }
fi

echo "==> Checking ALTOVPN-WG for Ubuntu ($DEB_ARCH, channel: $SELECTED_CHANNEL)..."

PYTHON_BIN="/usr/bin/python3"
if [[ ! -x "$PYTHON_BIN" ]]; then
  PYTHON_BIN="python3"
fi

read -r VERSION FILE_NAME DOWNLOAD_URL EXPECTED_SHA EXPECTED_SIZE < <(
  "$PYTHON_BIN" - "$MANIFEST_FILE" "$DEB_ARCH" <<'PY'
import json, sys

manifest = json.loads(open(sys.argv[1], encoding="utf-8").read())
arch = sys.argv[2]
version = manifest["latestVersion"]
arch_map = manifest.get("architectures") or {}
art = arch_map.get(arch) or manifest.get("artifact") or {}
print(
    version,
    art.get("fileName", ""),
    art.get("downloadUrl", ""),
    art.get("sha256", "").lower(),
    int(art.get("sizeBytes", 0)),
)
PY
)

if [[ -z "$DOWNLOAD_URL" || -z "$FILE_NAME" || -z "$EXPECTED_SHA" ]]; then
  echo "ERROR: Could not resolve Ubuntu ($DEB_ARCH) .deb package from manifest." >&2
  exit 1
fi

DEB_PATH="$WORK_DIR/$FILE_NAME"
echo "==> Downloading ALTOVPN-WG $VERSION ($FILE_NAME)..."
curl -fL --progress-bar "$DOWNLOAD_URL" -o "$DEB_PATH"
chmod 0644 "$DEB_PATH"

ACTUAL_SIZE="$(stat -c '%s' "$DEB_PATH")"
if [[ "$EXPECTED_SIZE" -gt 0 && "$ACTUAL_SIZE" -ne "$EXPECTED_SIZE" ]]; then
  echo "ERROR: Size mismatch! Expected $EXPECTED_SIZE bytes, got $ACTUAL_SIZE bytes." >&2
  exit 1
fi

echo "==> Verifying SHA-256 checksum..."
ACTUAL_SHA="$(sha256sum "$DEB_PATH" | awk '{print tolower($1)}')"
if [[ "$ACTUAL_SHA" != "$EXPECTED_SHA" ]]; then
  echo "ERROR: SHA-256 mismatch! Expected $EXPECTED_SHA, got $ACTUAL_SHA." >&2
  exit 1
fi
echo "==> Verified SHA-256: $ACTUAL_SHA"

SUDO=""
if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
  SUDO="sudo"
fi

echo "==> Installing $FILE_NAME and system dependencies via apt..."
$SUDO apt-get update -qq
$SUDO apt-get install -y "$DEB_PATH"

if command -v systemctl >/dev/null 2>&1 && [[ -d /run/systemd/system ]]; then
  if systemctl is-active --quiet altovpn-wg-helper.service; then
    echo "==> Helper daemon (altovpn-wg-helper.service) is active."
  else
    $SUDO systemctl enable --now altovpn-wg-helper.service || true
  fi
fi

echo "==> ALTOVPN-WG $VERSION ($SELECTED_CHANNEL) installed successfully!"
echo "    Launch from your Desktop Applications menu or run: altovpn-wg"
