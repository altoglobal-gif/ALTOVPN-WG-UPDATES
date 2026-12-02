#!/usr/bin/env bash
# ALTOVPN-WG macOS Installer Bootstrap Script (Apple Silicon arm64 & Intel x64)
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/altoglobal-gif/ALTOVPN-WG-UPDATES/main/install-macos.sh | bash
# Optional environment variables:
#   ALTOVPN_CHANNEL=stable|beta   (default: stable)
#   ALTOVPN_NO_LAUNCH=1           (skip opening app after installation)

set -euo pipefail

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "ERROR: install-macos.sh must be run on macOS." >&2
  exit 1
fi

RAW_ARCH="$(uname -m)"
case "$RAW_ARCH" in
  arm64|aarch64)
    MAC_ARCH="arm64"
    ;;
  x86_64)
    MAC_ARCH="x64"
    ;;
  *)
    echo "ERROR: Unsupported macOS architecture: $RAW_ARCH" >&2
    exit 1
    ;;
esac

CHANNEL="$(printf '%s' "${ALTOVPN_CHANNEL:-stable}" | tr '[:upper:]' '[:lower:]')"
case "$CHANNEL" in
  stable)
    API_URL="https://api.github.com/repos/altoglobal-gif/ALTOVPN-WG-UPDATES/contents/macos-stable.json?ref=main"
    MANIFEST_URL="https://raw.githubusercontent.com/altoglobal-gif/ALTOVPN-WG-UPDATES/main/macos-stable.json"
    ;;
  beta)
    API_URL="https://api.github.com/repos/altoglobal-gif/ALTOVPN-WG-UPDATES/contents/macos-beta.json?ref=beta"
    MANIFEST_URL="https://raw.githubusercontent.com/altoglobal-gif/ALTOVPN-WG-UPDATES/beta/macos-beta.json"
    ;;
  *)
    echo "ERROR: Unsupported ALTOVPN_CHANNEL '$CHANNEL' (expected 'stable' or 'beta')." >&2
    exit 1
    ;;
esac

WORK_DIR="$(mktemp -d /tmp/altovpn-wg-macos.XXXXXX)"
MOUNT_DIR="$WORK_DIR/mnt"
cleanup() {
  if [[ -d "$MOUNT_DIR" ]]; then
    hdiutil detach "$MOUNT_DIR" -force >/dev/null 2>&1 || true
  fi
  rm -rf "$WORK_DIR"
}
trap cleanup EXIT

echo "==> Checking ALTOVPN-WG for macOS ($MAC_ARCH, channel: $CHANNEL)..."
MANIFEST_FILE="$WORK_DIR/manifest.json"
curl -fsSL -H "Accept: application/vnd.github.raw" -H "User-Agent: ALTOVPN-Installer" "$API_URL" -o "$MANIFEST_FILE" 2>/dev/null \
  || curl -fsSL "$MANIFEST_URL" -o "$MANIFEST_FILE"

read -r VERSION FILE_NAME DOWNLOAD_URL EXPECTED_SHA EXPECTED_SIZE < <(
  /usr/bin/python3 - "$MANIFEST_FILE" "$MAC_ARCH" <<'PY'
import json, sys

manifest = json.loads(open(sys.argv[1], encoding="utf-8").read())
arch = sys.argv[2]
version = manifest["latestVersion"]

# Support per-arch map under "architectures" or default "artifact"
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
  echo "ERROR: Could not resolve macOS ($MAC_ARCH) DMG artifact from $MANIFEST_URL" >&2
  exit 1
fi

DMG_PATH="$WORK_DIR/$FILE_NAME"
echo "==> Downloading ALTOVPN-WG $VERSION ($FILE_NAME)..."
curl -fL --progress-bar "$DOWNLOAD_URL" -o "$DMG_PATH"

ACTUAL_SIZE="$(stat -f '%z' "$DMG_PATH")"
if [[ "$EXPECTED_SIZE" -gt 0 && "$ACTUAL_SIZE" -ne "$EXPECTED_SIZE" ]]; then
  echo "ERROR: Size mismatch! Expected $EXPECTED_SIZE bytes, got $ACTUAL_SIZE bytes." >&2
  exit 1
fi

echo "==> Verifying SHA-256 checksum..."
ACTUAL_SHA="$(shasum -a 256 "$DMG_PATH" | awk '{print tolower($1)}')"
if [[ "$ACTUAL_SHA" != "$EXPECTED_SHA" ]]; then
  echo "ERROR: SHA-256 mismatch! Expected $EXPECTED_SHA, got $ACTUAL_SHA." >&2
  exit 1
fi
echo "==> Verified SHA-256: $ACTUAL_SHA"

mkdir -p "$MOUNT_DIR"
echo "==> Mounting DMG..."
hdiutil attach "$DMG_PATH" -nobrowse -readonly -mountpoint "$MOUNT_DIR" >/dev/null

if [[ ! -d "$MOUNT_DIR/ALTOVPN-WG.app" ]]; then
  echo "ERROR: Mounted DMG does not contain ALTOVPN-WG.app." >&2
  exit 1
fi

if pgrep -x "ALTOVPN-WG" >/dev/null 2>&1; then
  echo "==> Closing running ALTOVPN-WG instance..."
  osascript -e 'tell application "ALTOVPN-WG" to quit' >/dev/null 2>&1 || killall "ALTOVPN-WG" >/dev/null 2>&1 || true
  sleep 1
fi

echo "==> Installing ALTOVPN-WG.app to /Applications (Administrator password may be requested)..."
sudo rm -rf "/Applications/ALTOVPN-WG.app"
sudo ditto "$MOUNT_DIR/ALTOVPN-WG.app" "/Applications/ALTOVPN-WG.app"
sudo xattr -dr com.apple.quarantine "/Applications/ALTOVPN-WG.app" >/dev/null 2>&1 || true
sudo chown -R root:admin "/Applications/ALTOVPN-WG.app"
sudo chmod -R go-w "/Applications/ALTOVPN-WG.app"

if [[ -x "/Applications/ALTOVPN-WG.app/Contents/Resources/install-helper.sh" ]]; then
  echo "==> Installing & starting ALTOVPN-WG privileged LaunchDaemon helper..."
  sudo "/Applications/ALTOVPN-WG.app/Contents/Resources/install-helper.sh"
fi

hdiutil detach "$MOUNT_DIR" -force >/dev/null 2>&1 || true
rmdir "$MOUNT_DIR" 2>/dev/null || true

echo "==> ALTOVPN-WG $VERSION installed to /Applications/ALTOVPN-WG.app!"
if [[ "${ALTOVPN_NO_LAUNCH:-0}" != "1" ]]; then
  open -a "/Applications/ALTOVPN-WG.app" || true
fi
