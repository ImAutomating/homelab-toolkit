# shellcheck shell=bash
DRY_RUN=0
LOG_FILE=
SUPPORT_URL=https://discord.gg/automating
if [[ -t 1 && -z "${NO_COLOR:-}" && "${TERM:-dumb}" != dumb ]]; then
    ACCENT=$'\e[38;2;91;234;198m'
    RESET=$'\e[0m'
else
    ACCENT='' RESET=''
fi

say() { printf '%s\n' "$*"; }
warn() { printf 'Warning: %s\n' "$*" >&2; }
fail() { printf 'Error: %s\n' "$*" >&2; return 1; }
has() { command -v "$1" >/dev/null 2>&1; }
heading() { printf '\n%s%s%s\n' "$ACCENT" "$*" "$RESET"; }

require_interactive() {
    [[ -t 0 ]] || fail 'Package installation requires an interactive terminal for confirmation.'
}

confirm() {
    local answer
    require_interactive || return 1
    printf '%s [y/N] ' "$1"
    IFS= read -r answer || return 1
    [[ "$answer" == y || "$answer" == Y || "$answer" == yes || "$answer" == YES ]]
}

require_root() {
    (( EUID == 0 )) || fail 'Run the reviewed toolkit with sudo to apply changes.'
}

# Never source a data/config file as shell code.
os_field() {
    local key="$1" file="${2:-/etc/os-release}" value
    [[ -r "$file" ]] || return 1
    value="$(awk -v k="$key" 'index($0,k "=")==1 {print substr($0,length(k)+2); exit}' "$file")"
    value="${value%\"}"; value="${value#\"}"
    value="${value%\'}"; value="${value#\'}"
    printf '%s\n' "$value"
}

is_proxmox() { has pveversion || [[ -d /etc/pve && -e /usr/bin/pvesh ]]; }
supported_apt() {
    local id
    id="$(os_field ID)" || return 1
    if is_proxmox; then return 1; fi
    [[ "$id" == ubuntu || "$id" == debian ]] && has apt-get && has dpkg-query
}

require_apt() {
    supported_apt || fail 'APT maintenance supports Ubuntu and Debian only; Proxmox hosts are excluded.'
}

# Files are created only for real maintenance, and remain private.
start_log() {
    local dir=/var/log/homelab-toolkit
    (( DRY_RUN == 0 )) || return 0
    require_root || return 1
    if [[ -L "$dir" ]]; then fail 'Refusing a symlinked log directory.'; return 1; fi
    install -d -m 0700 -- "$dir" || return 1
    [[ "$(stat -c '%u:%a' -- "$dir")" == 0:700 ]] || { fail 'Unsafe log directory ownership or permissions.'; return 1; }
    LOG_FILE="$(mktemp "$dir/maintenance-$(date -u +%Y%m%dT%H%M%SZ)-XXXXXX.log")" || return 1
    printf 'Homelab Toolkit %s | UTC %s\n' "$VERSION" "$(date -u +%FT%TZ)" > "$LOG_FILE"
    say "Log: $LOG_FILE"
}

# Preserve exit status even when piping through tee. Keep interactive programs
# attached to the terminal; log the command and status instead of their output.
logged() {
    local rc=0
    if [[ -n "$LOG_FILE" ]]; then
        printf '[%s] ' "$(date -u +%FT%TZ)" >> "$LOG_FILE"
        printf '%q ' "$@" >> "$LOG_FILE"
        printf '\n' >> "$LOG_FILE"
    fi
    "$@" || rc=$?
    if [[ -n "$LOG_FILE" ]]; then printf 'exit=%s\n' "$rc" >> "$LOG_FILE"; fi
    return "$rc"
}

show_logs() {
    local f found=0
    heading 'Maintenance logs'
    for f in /var/log/homelab-toolkit/maintenance-*.log; do
        [[ -f "$f" && ! -L "$f" ]] || continue
        found=1
        printf '\n--- %s ---\n' "${f##*/}"
        cat -- "$f" || return 1
    done
    (( found )) || say 'No readable maintenance logs found (root may be required).'
}
