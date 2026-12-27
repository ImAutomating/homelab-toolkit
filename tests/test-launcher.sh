#!/usr/bin/env bash
# Test the launcher against a local mock GitHub archive. Never access the network.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
fail_test() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

mkdir -p "$tmp/bin" "$tmp/tree/homelab-toolkit-main"
# Use the actual source to verify that the launcher forwards arguments.
cp -R homelab.sh VERSION core modules "$tmp/tree/homelab-toolkit-main/"
tar -czf "$tmp/good.tar.gz" -C "$tmp/tree" homelab-toolkit-main
cat > "$tmp/bin/curl" <<'MOCK'
#!/usr/bin/env bash
set -eu
out=
while (( $# )); do
    case "$1" in
        -o) out="$2"; shift 2;;
        https://*) [[ "$1" == 'https://github.com/ImAutomating/homelab-toolkit/archive/refs/heads/main.tar.gz' ]] || exit 1; shift;;
        *) shift;;
    esac
done
[[ -n "$out" ]] || exit 1
cp -- "$HOMELAB_TEST_ARCHIVE" "$out"
MOCK
chmod +x "$tmp/bin/curl"
export PATH="$tmp/bin:$PATH"
export HOMELAB_TEST_ARCHIVE="$tmp/good.tar.gz"
[[ "$(bash cpanel/homelab.sh version)" == "$(cat VERSION)" ]] || fail_test 'version forwarding'
[[ "$(bash cpanel/homelab.sh help)" == *'dry-run'* ]] || fail_test 'help forwarding'
if bash cpanel/homelab.sh unknown >/dev/null 2>&1; then fail_test 'exit status forwarding'; fi

# No payload should execute if transport, archive, path, type or syntax validation fails.
export HOMELAB_TEST_ARCHIVE="$tmp/missing.tar.gz"
if bash cpanel/homelab.sh version >/dev/null 2>&1; then fail_test 'failed download accepted'; fi
printf 'invalid archive' > "$tmp/not-gzip"
export HOMELAB_TEST_ARCHIVE="$tmp/not-gzip"
if bash cpanel/homelab.sh version >/dev/null 2>&1; then fail_test 'corrupt archive accepted'; fi
ln -s /etc/passwd "$tmp/tree/homelab-toolkit-main/link"
tar -czf "$tmp/link.tar.gz" -C "$tmp/tree" homelab-toolkit-main
export HOMELAB_TEST_ARCHIVE="$tmp/link.tar.gz"
if bash cpanel/homelab.sh version >/dev/null 2>&1; then fail_test 'link accepted'; fi
rm "$tmp/tree/homelab-toolkit-main/link"
printf 'if then\n' > "$tmp/tree/homelab-toolkit-main/broken.sh"
tar -czf "$tmp/broken.tar.gz" -C "$tmp/tree" homelab-toolkit-main
export HOMELAB_TEST_ARCHIVE="$tmp/broken.tar.gz"
if bash cpanel/homelab.sh version >/dev/null 2>&1; then fail_test 'broken script accepted'; fi
rm "$tmp/tree/homelab-toolkit-main/broken.sh"
mv "$tmp/tree/homelab-toolkit-main" "$tmp/tree/other-project"
tar -czf "$tmp/wrong-root.tar.gz" -C "$tmp/tree" other-project
export HOMELAB_TEST_ARCHIVE="$tmp/wrong-root.tar.gz"
if bash cpanel/homelab.sh version >/dev/null 2>&1; then fail_test 'incorrect archive root accepted'; fi

printf 'PASS: permanent launcher, argument/status forwarding and fail-closed archive validation.\n'
