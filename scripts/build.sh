#!/usr/bin/env bash
# Build a standalone script from the local reviewed source.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
version="$(cat VERSION)"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[a-zA-Z0-9.-]+)?$ ]] || exit 1
mkdir -p dist
tmp="$(mktemp dist/.homelab-XXXXXX)"
trap 'rm -f -- "$tmp"' EXIT
{
    printf '#!/usr/bin/env bash\n# Homelab Toolkit by Automating | generated standalone bundle\n'
    sed 's/^/# /' LICENSE
    printf '\nset -uo pipefail\nVERSION=%q\n' "$version"
    for file in core/common.sh core/health.sh modules/apt.sh modules/apps.sh core/cli.sh; do
        printf '\n# --- %s ---\n' "$file"
        cat "$file"
        printf '\n'
    done
    printf 'main "$@"\n'
} > "$tmp"
bash -n "$tmp"
chmod 0755 "$tmp"
mv -f -- "$tmp" dist/homelab
(cd dist && sha256sum homelab > homelab.sha256)
printf 'Built dist/homelab and dist/homelab.sha256\n'
