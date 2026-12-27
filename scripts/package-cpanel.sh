#!/usr/bin/env bash
# Package only the permanent custom-domain launcher, not the toolkit source.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
bash -n cpanel/homelab.sh
mkdir -p dist
zip_path="$PWD/dist/Homelab-Toolkit-Launcher-cPanel.zip"
rm -f -- "$zip_path"
(cd cpanel && zip -X -q "$zip_path" homelab.sh)
unzip -tq "$zip_path"
printf 'cPanel launcher: %s\n' "$zip_path"
printf 'Launcher SHA-256: %s\n' "$(sha256sum cpanel/homelab.sh | cut -d ' ' -f 1)"
