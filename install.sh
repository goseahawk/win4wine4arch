#!/bin/bash
# Installs (or updates) win4wine4arch and starts it:
#   curl -fsSL https://raw.githubusercontent.com/goseahawk/win4wine4arch/main/install.sh | bash
set -euo pipefail
if [[ $EUID -eq 0 ]]; then
  echo "Run this as yourself, not with sudo." >&2
  exit 1
fi
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
echo "Downloading win4wine4arch..."
curl -fsSL https://raw.githubusercontent.com/goseahawk/win4wine4arch/main/win4wine4arch -o "$tmp"
bash -n "$tmp"
echo "Installing it (this needs your password)..."
sudo install -m 755 "$tmp" /usr/local/bin/win4wine4arch
rm -f "$tmp"
trap - EXIT
exec /usr/local/bin/win4wine4arch </dev/tty
