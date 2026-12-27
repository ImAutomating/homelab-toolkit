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
    say 'Refreshing APT package indexes (no packages will be installed).'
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
    local -a command=(apt-get --no-remove --assume-yes -o Dpkg::Options::=--force-confold)
    if (( $# )); then command+=(--only-upgrade install "$@"); else command+=(upgrade); fi
    if (( DRY_RUN )); then
        heading 'Dry run — cached APT plan'
        apt_plan "$@"
        return $?
    fi
    require_root || return 1
    require_interactive || return 1
    warn 'Package updates may restart services or require a reboot. Verify recoverable backups first.'
    preflight || return 1
    # Refuse to upgrade if any index fetch failed.
    apt_refresh || return 1
    heading 'Proposed APT changes'
    apt_plan "$@" || { fail 'APT simulation failed. No package installation attempted.'; return 1; }
    say 'The normal APT confirmation will be handled automatically. Modified configuration files will be kept.'
    confirm 'Apply the displayed package upgrade?' || { say 'Cancelled. No packages installed.'; return 1; }
    # The single explicit confirmation authorises only this operation. Use the
    # noninteractive Debian frontend; preserve modified dpkg/ucf config files.
    # needrestart list-only mode avoids extra needrestart prompts/restarts;
    # individual packages can still restart services in their maintainer scripts.
    DEBIAN_FRONTEND=noninteractive UCF_FORCE_CONFFOLD=1 NEEDRESTART_MODE=l \
        logged "${command[@]}" || { fail 'Package operation failed. Inspect APT output and logs before retrying.'; return 1; }
    heading 'Package upgrade complete'
    health
}
