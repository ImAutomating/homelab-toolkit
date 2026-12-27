# shellcheck shell=bash
# APT upgrade deliberately avoids dist-upgrade/full-upgrade and package removal.
# --dry-run and check use the currently cached metadata, without refresh.
apt_plan() {
    require_apt || return 1
    if (( $# )); then
        LC_ALL=C apt-get -s --no-remove --only-upgrade install "$@"
    else
        LC_ALL=C apt-get -s --no-remove upgrade
    fi
}

apt_refresh() {
    require_apt || return 1
    if (( DRY_RUN )); then
        say '[dry-run] Would refresh package metadata with apt-get update.'
        return 0
    fi
    require_root || return 1
    confirm 'Refresh APT package indexes? No packages will be installed.' || { say 'Cancelled.'; return 1; }
    start_log || return 1
    logged apt-get -o APT::Update::Error-Mode=any update
}

apt_check() {
    heading 'Available system package updates (cached metadata)'
    say 'Use Refresh package indexes for a current view.'
    apt_plan "$@"
}

apt_upgrade() {
    require_apt || return 1
    local -a command=(apt-get --no-remove)
    if (( $# )); then command+=(--only-upgrade install "$@"); else command+=(upgrade); fi
    if (( DRY_RUN )); then
        heading 'Dry run — cached APT plan'
        apt_plan "$@"
        return $?
    fi
    require_root || return 1
    warn 'Package updates may restart services or require a reboot. Verify recoverable backups first.'
    preflight || return 1
    # Refuse to upgrade if any index fetch failed.
    apt_refresh || return 1
    heading 'Proposed APT changes'
    apt_plan "$@" || { fail 'APT simulation failed. No package installation attempted.'; return 1; }
    confirm 'Apply the displayed package upgrade? APT may prompt again.' || { say 'Cancelled.'; return 1; }
    # Keep APT interactive; no -y, no force flags, no automatic reboot.
    logged "${command[@]}" || { fail 'Package operation failed. Inspect APT output and logs before retrying.'; return 1; }
    heading 'Package upgrade complete'
    health
}
