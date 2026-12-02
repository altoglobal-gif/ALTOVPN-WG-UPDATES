#!/usr/bin/env bash
# ALTOVPN-WG Universal Unix Installer Dispatcher (macOS & Ubuntu)
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/altoglobal-gif/ALTOVPN-WG-UPDATES/main/install.sh | bash

set -euo pipefail

BASE_RAW="https://raw.githubusercontent.com/altoglobal-gif/ALTOVPN-WG-UPDATES/main"
OS_NAME="$(uname -s)"

case "$OS_NAME" in
  Darwin)
    exec bash <(curl -fsSL "$BASE_RAW/install-macos.sh") "$@"
    ;;
  Linux)
    exec bash <(curl -fsSL "$BASE_RAW/install-ubuntu.sh") "$@"
    ;;
  *)
    echo "ERROR: Unsupported OS '$OS_NAME'. On Windows PowerShell, run:" >&2
    echo "  irm https://raw.githubusercontent.com/altoglobal-gif/ALTOVPN-WG-UPDATES/main/install.ps1 | iex" >&2
    exit 1
    ;;
esac
