# shellcheck shell=bash
# --dry-run and check use cached APT metadata, without refresh.
apt_simulate() {
    require_apt || return 1
    LC_ALL=C apt-get -s "$@"
}

apt_plan() {
    if (( $# )); then
        apt_simulate --no-remove --only-upgrade install "$@"
    else
        # Equivalent to apt upgrade: new dependencies are allowed, removals are not.
        apt_simulate --no-remove --with-new-pkgs upgrade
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

# All package-changing actions share the same validated plan and one approval.
# Callers supply package names only through the fixed installed-app registry.
apt_maintain() {
    local action="$1" plan fresh_plan prompt completion needs_refresh=0
    local -a args=() apply_opts=(
        --assume-yes
        -o Dpkg::Options::=--force-confold
        -o APT::Get::allow-remove-essential=false
        -o APT::Get::allow-downgrades=false
        -o APT::Get::allow-change-held-packages=false
    )
    shift
    require_apt || return 1
    case "$action" in
        upgrade)
            (( $# == 0 )) || return 2
            args=(--no-remove --with-new-pkgs upgrade)
            needs_refresh=1
            prompt='Apply the displayed package upgrade? New dependencies may be installed; removals are blocked.'
            completion='Package upgrade complete';;
        app)
            (( $# > 0 )) || return 2
            args=(--no-remove --only-upgrade install "$@")
            needs_refresh=1
            prompt='Apply the displayed application package upgrade?'
            completion='Application package upgrade complete';;
        full-upgrade)
            (( $# == 0 )) || return 2
            args=(dist-upgrade)
            needs_refresh=1
            warn 'Full upgrade may install or REMOVE packages. Review the complete plan, check backups and ensure console access.'
            prompt='Apply FULL UPGRADE, including any displayed package removals?'
            completion='Full package upgrade complete';;
        autoremove)
            (( $# == 0 )) || return 2
            args=(autoremove)
            warn 'Autoremove will uninstall packages APT considers no longer needed. Verify every listed removal.'
            prompt='Remove the displayed unused packages?'
            completion='Unused package cleanup complete';;
        autoclean)
            (( $# == 0 )) || return 2
            args=(autoclean)
            apply_opts=(--assume-yes)
            prompt='Remove the displayed obsolete cached package files? No installed packages will be uninstalled.'
            completion='Obsolete package cache cleanup complete';;
        *) fail 'Unsupported APT maintenance action.'; return 2;;
    esac

    if (( DRY_RUN )); then
        heading 'Dry run — cached APT plan'
        apt_simulate "${args[@]}"
        return $?
    fi
    require_root || return 1
    require_interactive || return 1
    if (( needs_refresh )); then
        warn 'Package updates may restart services or require a reboot. Verify recoverable backups first.'
        preflight || return 1
        # Refuse to upgrade if any index fetch failed.
        apt_refresh || return 1
    elif [[ "$action" == autoremove ]]; then
        package_preflight || return 1
    fi

    heading 'Proposed APT changes'
    plan="$(apt_simulate "${args[@]}")" || { fail 'APT simulation failed. No changes applied.'; return 1; }
    say "$plan"
    if [[ "$action" != autoclean ]]; then
        say 'Normal APT prompts will be handled automatically; modified configuration files will be kept.'
    fi
    confirm "$prompt" || { say 'Cancelled. No package or cache changes applied.'; return 1; }
    # Recheck the plan after approval. There is still a small race between
    # simulation and APT acquiring its own locks; APT retains its native safeguards.
    fresh_plan="$(apt_simulate "${args[@]}")" || { fail 'Could not revalidate the APT plan. No changes applied.'; return 1; }
    if [[ "$plan" != "$fresh_plan" ]]; then
        fail 'APT plan changed after approval. Review a new plan before retrying.'
        return 1
    fi
    if (( ! needs_refresh )); then start_log || return 1; fi

    # The single confirmation authorises only this operation. Noninteractive
    # debconf and needrestart list-only mode suppress ordinary repeat prompts.
    DEBIAN_FRONTEND=noninteractive UCF_FORCE_CONFFOLD=1 NEEDRESTART_MODE=l \
        logged apt-get "${apply_opts[@]}" "${args[@]}" ||
        { fail 'APT operation failed. Inspect its output and logs before retrying.'; return 1; }
    heading "$completion"
    if [[ "$action" != autoclean ]]; then health; fi
}

apt_upgrade() {
    if (( $# )); then apt_maintain app "$@"; else apt_maintain upgrade; fi
}
apt_full_upgrade() { apt_maintain full-upgrade; }
apt_autoremove() { apt_maintain autoremove; }
apt_autoclean() { apt_maintain autoclean; }
