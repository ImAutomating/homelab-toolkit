#!/usr/bin/env bash
# Tests use function overrides and simulated output; never run real package updates.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
fail_test() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
expect_contains() { [[ "$1" == *"$2"* ]] || fail_test "Expected: $2; got: $1"; }
[[ "$(bash homelab.sh version)" == "$(cat VERSION)" ]] || fail_test version
expect_contains "$(bash homelab.sh help)" 'update app'
if bash homelab.sh unknown >/dev/null 2>&1; then fail_test 'unknown command'; fi
if bash homelab.sh --nonsense >/dev/null 2>&1; then fail_test 'unknown flag'; fi
if bash homelab.sh menu </dev/null >/dev/null 2>&1; then fail_test 'menu without tty'; fi

VERSION='test'
source core/common.sh
source core/health.sh
source modules/apt.sh
source modules/apps.sh
source core/cli.sh

tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
printf 'ID="ubuntu"\nPRETTY_NAME="Ubuntu test"\n' > "$tmp/os"
[[ "$(os_field ID "$tmp/os")" == ubuntu ]] || fail_test 'OS parsing'
expect_contains "$(os_field PRETTY_NAME "$tmp/os")" 'Ubuntu test'

supported_apt() { return 0; }
APT_MOCK_FAILURE='none'
apt-get() {
    printf '%s\n' "$*" >> "$tmp/apt.calls"
    if [[ "$APT_MOCK_FAILURE" == refresh && "$1" == -o ]]; then return 1; fi
    if [[ "$APT_MOCK_FAILURE" == simulation && "$1" == -s ]]; then return 1; fi
    if [[ "$1" == -s ]]; then say 'SIMULATED'; else say 'MOCK'; fi
}
start_log() { printf 'LOG\n' >> "$tmp/log.calls"; }
require_root() { return 0; }
preflight() { return 0; }
health() { say 'MOCK HEALTH'; }

DRY_RUN=1
expect_contains "$(apt_upgrade)" SIMULATED
expect_contains "$(apt_upgrade cloudflared)" SIMULATED
apt_refresh >/dev/null
[[ ! -e "$tmp/log.calls" ]] || fail_test 'dry run wrote log'
[[ "$(cat "$tmp/apt.calls")" == $'-s --no-remove upgrade\n-s --no-remove --only-upgrade install cloudflared' ]] || fail_test 'dry-run mutation'
DRY_RUN=0
: > "$tmp/apt.calls"
confirm() { return 1; }
if apt_upgrade >/dev/null 2>&1; then fail_test 'cancelled refresh'; fi
[[ ! -s "$tmp/apt.calls" ]] || fail_test 'cancelled refresh altered state'
confirm() { [[ "$1" == Refresh* ]]; }
if apt_upgrade >/dev/null 2>&1; then fail_test 'cancelled upgrade'; fi
[[ "$(cat "$tmp/apt.calls")" == $'-o APT::Update::Error-Mode=any update\n-s --no-remove upgrade' ]] || fail_test 'cancelled upgrade applied changes'
: > "$tmp/apt.calls"
confirm() { return 0; }
apt_upgrade >/dev/null 2>&1
[[ "$(cat "$tmp/apt.calls")" == $'-o APT::Update::Error-Mode=any update\n-s --no-remove upgrade\n--no-remove upgrade' ]] || fail_test 'approved upgrade flow'

# Failure paths: refresh/simulation failures block application.
: > "$tmp/apt.calls"
APT_MOCK_FAILURE='refresh'
if apt_upgrade >/dev/null 2>&1; then fail_test 'failed refresh'; fi
[[ "$(cat "$tmp/apt.calls")" == '-o APT::Update::Error-Mode=any update' ]] || fail_test 'continued after refresh failure'
: > "$tmp/apt.calls"
APT_MOCK_FAILURE='simulation'
if apt_upgrade >/dev/null 2>&1; then fail_test 'failed simulation'; fi
[[ "$(cat "$tmp/apt.calls")" == $'-o APT::Update::Error-Mode=any update\n-s --no-remove upgrade' ]] || fail_test 'continued after simulation failure'

dpkg-query() { [[ "${*: -1}" == cloudflared ]] && printf 'install ok installed'; }
[[ "$(installed_packages cloudflared)" == cloudflared ]] || fail_test 'package detection'
[[ "$(app_mode cloudflared)" == 'APT update' ]] || fail_test 'APT adapter'
[[ "$(app_mode database)" == 'Manual only' ]] || fail_test 'manual adapter'
app_detect immich 'ghcr.io/immich-app/immich-server:v1.2.3' || fail_test 'Immich detection'
if app_detect immich 'busybox:latest'; then fail_test 'false positive'; fi
if update_app 'anything; rm /' >/dev/null 2>&1; then fail_test 'unexpected app ID'; fi
if update_app immich >/dev/null 2>&1; then fail_test 'unsupported app update'; fi

bash scripts/build.sh
(cd dist && sha256sum -c homelab.sha256)
[[ "$(bash dist/homelab version)" == "$(cat VERSION)" ]] || fail_test 'bundle version'
expect_contains "$(bash dist/homelab help)" 'dry-run'
say 'PASS: CLI, OS parsing, app detection, simulated update safety and standalone build.'
