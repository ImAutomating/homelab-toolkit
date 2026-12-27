#!/usr/bin/env bash
# Tests use function overrides and simulated output; never run real package updates.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
fail_test() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
expect_contains() { [[ "$1" == *"$2"* ]] || fail_test "Expected: $2; got: $1"; }
[[ "$(bash homelab.sh version)" == "$(cat VERSION)" ]] || fail_test version
expect_contains "$(bash homelab.sh help)" 'update app'
expect_contains "$(bash homelab.sh help)" 'system full-upgrade'
if bash homelab.sh unknown >/dev/null 2>&1; then fail_test 'unknown command'; fi
if bash homelab.sh --nonsense >/dev/null 2>&1; then fail_test 'unknown flag'; fi
if bash homelab.sh menu </dev/null >/dev/null 2>&1; then fail_test 'menu without tty'; fi
if bash homelab.sh system </dev/null >/dev/null 2>&1; then fail_test 'system menu without tty'; fi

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

SUPPORTED_APT=1
supported_apt() { (( SUPPORTED_APT )); }
APT_MOCK_FAILURE='none'
apt-get() {
    printf '%s\n' "$*" >> "$tmp/apt.calls"
    if [[ "$APT_MOCK_FAILURE" == refresh && "$1" == -o ]]; then return 1; fi
    if [[ "$APT_MOCK_FAILURE" == simulation && "$1" == -s ]]; then return 1; fi
    if [[ "$1" == --assume-yes ]]; then
        printf '%s\n' "${DEBIAN_FRONTEND:-unset}|${UCF_FORCE_CONFFOLD:-unset}|${NEEDRESTART_MODE:-unset}" >> "$tmp/apt.env"
        if [[ "$APT_MOCK_FAILURE" == apply ]]; then return 1; fi
    fi
    if [[ "$1" == -s ]]; then
        if [[ "$APT_MOCK_FAILURE" == drift && "$(grep -c '^-s ' "$tmp/apt.calls")" -gt 1 ]]; then
            say 'CHANGED'
        else
            say 'SIMULATED'
        fi
    else
        say 'MOCK'
    fi
}
start_log() { printf 'LOG\n' >> "$tmp/log.calls"; }
ROOT_ALLOWED=1
require_root() { (( ROOT_ALLOWED )); }
INTERACTIVE=1
require_interactive() { (( INTERACTIVE )); }
preflight() { return 0; }
package_preflight() { return 0; }
health() { say 'MOCK HEALTH'; }
CONFIRM_APPROVED=0
confirm() { printf '%s\n' "$1" >> "$tmp/confirm.calls"; (( CONFIRM_APPROVED )); }
SYSTEMD_AVAILABLE=1
systemd_available() { (( SYSTEMD_AVAILABLE )); }
systemctl() { printf '%s\n' "$*" >> "$tmp/systemctl.calls"; }

reset_calls() {
    : > "$tmp/apt.calls"
    : > "$tmp/confirm.calls"
    : > "$tmp/apt.env"
    : > "$tmp/log.calls"
    : > "$tmp/systemctl.calls"
}
assert_calls() {
    [[ "$(cat "$tmp/apt.calls")" == "$1" ]] || fail_test "Unexpected APT commands: $(cat "$tmp/apt.calls")"
}
assert_one_confirmation() {
    [[ "$(wc -l < "$tmp/confirm.calls")" -eq 1 ]] || fail_test 'expected exactly one confirmation'
}
assert_no_apply() {
    [[ ! -s "$tmp/apt.env" ]] || fail_test 'unexpected real APT operation'
    [[ ! -s "$tmp/systemctl.calls" ]] || fail_test 'unexpected reboot'
}
apply_flags='--assume-yes -o Dpkg::Options::=--force-confold -o APT::Get::allow-remove-essential=false -o APT::Get::allow-downgrades=false -o APT::Get::allow-change-held-packages=false'
refresh_call='-o APT::Update::Error-Mode=any update'
upgrade_plan='-s --no-remove --with-new-pkgs upgrade'

reset_calls
DRY_RUN=1
expect_contains "$(apt_upgrade)" SIMULATED
expect_contains "$(apt_upgrade cloudflared)" SIMULATED
expect_contains "$(system_command full-upgrade 2>/dev/null)" SIMULATED
expect_contains "$(system_command autoremove 2>/dev/null)" SIMULATED
expect_contains "$(system_command autoclean)" SIMULATED
expect_contains "$(system_command reboot)" 'Would request a reboot'
apt_refresh >/dev/null
[[ ! -s "$tmp/log.calls" ]] || fail_test 'dry run wrote log'
[[ ! -s "$tmp/confirm.calls" ]] || fail_test 'dry run requested confirmation'
assert_no_apply
assert_calls "$(printf '%s\n' "$upgrade_plan" '-s --no-remove --only-upgrade install cloudflared' '-s dist-upgrade' '-s autoremove' '-s autoclean')"

DRY_RUN=0
reset_calls
INTERACTIVE=0
if apt_upgrade >/dev/null 2>&1; then fail_test 'noninteractive upgrade'; fi
[[ ! -s "$tmp/apt.calls" ]] || fail_test 'noninteractive upgrade refreshed or changed packages'
INTERACTIVE=1
ROOT_ALLOWED=0
if apt_full_upgrade >/dev/null 2>&1; then fail_test 'non-root full upgrade'; fi
[[ ! -s "$tmp/apt.calls" ]] || fail_test 'non-root full upgrade refreshed or changed packages'
ROOT_ALLOWED=1
SUPPORTED_APT=0
if system_reboot >/dev/null 2>&1; then fail_test 'unsupported host reboot'; fi
if apt_autoremove >/dev/null 2>&1; then fail_test 'unsupported APT cleanup'; fi
assert_no_apply
SUPPORTED_APT=1

apt_refresh >/dev/null
assert_calls "$refresh_call"
[[ ! -s "$tmp/confirm.calls" ]] || fail_test 'refresh requested confirmation'
reset_calls
if apt_upgrade >/dev/null 2>&1; then fail_test 'cancelled upgrade'; fi
assert_calls "$(printf '%s\n' "$refresh_call" "$upgrade_plan")"
assert_one_confirmation
assert_no_apply
reset_calls
if apt_full_upgrade >/dev/null 2>&1; then fail_test 'cancelled full upgrade'; fi
assert_calls "$(printf '%s\n' "$refresh_call" '-s dist-upgrade')"
assert_one_confirmation
assert_no_apply
reset_calls
if apt_autoremove >/dev/null 2>&1; then fail_test 'cancelled autoremove'; fi
assert_calls '-s autoremove'
assert_one_confirmation
assert_no_apply
reset_calls
if apt_autoclean >/dev/null 2>&1; then fail_test 'cancelled autoclean'; fi
assert_calls '-s autoclean'
assert_one_confirmation
assert_no_apply
reset_calls
if system_reboot >/dev/null 2>&1; then fail_test 'cancelled reboot'; fi
assert_one_confirmation
assert_no_apply

# Approved operations: exact separate plans, one confirmation, revalidation, then apply.
CONFIRM_APPROVED=1
reset_calls
apt_upgrade >/dev/null 2>&1
assert_calls "$(printf '%s\n' "$refresh_call" "$upgrade_plan" "$upgrade_plan" "$apply_flags --no-remove --with-new-pkgs upgrade")"
assert_one_confirmation
[[ "$(cat "$tmp/apt.env")" == 'noninteractive|1|l' ]] || fail_test 'noninteractive configuration'
reset_calls
apt_upgrade cloudflared >/dev/null 2>&1
assert_calls "$(printf '%s\n' "$refresh_call" '-s --no-remove --only-upgrade install cloudflared' '-s --no-remove --only-upgrade install cloudflared' "$apply_flags --no-remove --only-upgrade install cloudflared")"
assert_one_confirmation
reset_calls
system_command full-upgrade >/dev/null 2>&1
assert_calls "$(printf '%s\n' "$refresh_call" '-s dist-upgrade' '-s dist-upgrade' "$apply_flags dist-upgrade")"
assert_one_confirmation
reset_calls
system_command autoremove >/dev/null 2>&1
assert_calls "$(printf '%s\n' '-s autoremove' '-s autoremove' "$apply_flags autoremove")"
assert_one_confirmation
reset_calls
system_command autoclean >/dev/null 2>&1
assert_calls "$(printf '%s\n' '-s autoclean' '-s autoclean' '--assume-yes autoclean')"
assert_one_confirmation
reset_calls
SYSTEMD_AVAILABLE=0
if system_reboot >/dev/null 2>&1; then fail_test 'reboot with no systemd'; fi
assert_no_apply
[[ ! -s "$tmp/confirm.calls" ]] || fail_test 'reboot confirmed with no systemd'
SYSTEMD_AVAILABLE=1
system_command reboot >/dev/null 2>&1
[[ "$(cat "$tmp/systemctl.calls")" == reboot ]] || fail_test 'explicit reboot command'
[[ -s "$tmp/log.calls" ]] || fail_test 'reboot not logged'
assert_one_confirmation
[[ ! -s "$tmp/apt.calls" ]] || fail_test 'reboot touched APT'

# Failure paths: refresh/simulation failures and plan drift block application.
reset_calls
APT_MOCK_FAILURE='refresh'
if apt_upgrade >/dev/null 2>&1; then fail_test 'failed refresh'; fi
assert_calls "$refresh_call"
reset_calls
APT_MOCK_FAILURE='simulation'
if apt_upgrade >/dev/null 2>&1; then fail_test 'failed simulation'; fi
assert_calls "$(printf '%s\n' "$refresh_call" "$upgrade_plan")"
[[ ! -s "$tmp/confirm.calls" ]] || fail_test 'asked for confirmation after failed simulation'
reset_calls
APT_MOCK_FAILURE='drift'
if apt_full_upgrade >/dev/null 2>&1; then fail_test 'changed upgrade plan accepted'; fi
assert_calls "$(printf '%s\n' "$refresh_call" '-s dist-upgrade' '-s dist-upgrade')"
assert_one_confirmation
assert_no_apply
reset_calls
APT_MOCK_FAILURE='drift'
if apt_autoremove >/dev/null 2>&1; then fail_test 'changed autoremove plan accepted'; fi
assert_calls "$(printf '%s\n' '-s autoremove' '-s autoremove')"
assert_no_apply
reset_calls
APT_MOCK_FAILURE='apply'
if apt_upgrade >/dev/null 2>&1; then fail_test 'failed installation returned success'; fi
assert_one_confirmation
APT_MOCK_FAILURE='none'
if system_command release-upgrade >/dev/null 2>&1; then fail_test 'OS release upgrade unexpectedly supported'; fi
if system_command upgrade extra >/dev/null 2>&1; then fail_test 'unexpected arguments'; fi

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
say 'PASS: CLI, system maintenance, single confirmation, plan revalidation, reboot safety, application discovery and standalone build.'
