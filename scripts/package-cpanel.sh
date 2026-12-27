#!/usr/bin/env bash
# Build the exact static files to extract into the automating.pw document root.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
bash scripts/build.sh
version="$(cat VERSION)"
stage="$(mktemp -d)"
trap 'rm -rf -- "$stage"' EXIT

install -m 0644 dist/homelab "$stage/homelab.sh"
printf '%s\n' "$version" > "$stage/homelab.version"
(
    cd "$stage"
    sha256sum homelab.sh > homelab.sh.sha256
    sha256sum -c homelab.sh.sha256
)
zip_path="$PWD/dist/Homelab-Toolkit-${version}-cPanel.zip"
# Fresh archive: never retain files from an earlier version.
rm -f -- "$zip_path"
(
    cd "$stage"
    zip -X -q "$zip_path" homelab.sh homelab.sh.sha256 homelab.version
)
unzip -tq "$zip_path"
printf 'cPanel package: %s\n' "$zip_path"
printf 'SHA-256: %s\n' "$(cut -d ' ' -f 1 "$stage/homelab.sh.sha256")"
