# shellcheck shell=bash
usage() {
    cat <<HELP
Homelab Toolkit $VERSION | by Automating

Usage: homelab [--dry-run] [command]

  menu                 Interactive maintenance menu (default)
  system               Open the System Maintenance submenu
  check                Simulate system updates using cached APT indexes
  refresh              Refresh APT indexes (root; no packages installed)
  detect               Detect known applications
  update system        Upgrade packages including new dependencies (no removals)
  update app <id>      Upgrade detected APT-managed application packages
  system refresh       Refresh APT indexes
  system check         Preview available package upgrades
  system upgrade       Upgrade packages including new dependencies (no removals)
  system full-upgrade  Full package upgrade (may remove packages)
  system autoremove    Preview and remove unused packages
  system autoclean     Preview and clean obsolete package cache
  system reboot-status Show the operating system reboot-required marker
  system reboot        Reboot only after explicit confirmation
  docker               List Docker containers (no updates)
  health               Show system health
  logs                 View maintenance action logs
  self-update          Explain the verified-bundle update workflow
  version              Show the toolkit version
  help                 Show this help

--dry-run never refreshes indexes, installs/removes packages, cleans cache,
reboots or creates logs.
Support: $SUPPORT_URL
HELP
}
self_update() {
    heading 'Toolkit updates'
    say 'The custom-domain launcher fetches the current GitHub main snapshot every run.'
    say 'Automatic replacement of an installed standalone script remains disabled.'
    say 'Build a reviewed tagged revision with scripts/build.sh, compare the bundle'
    say 'against an independently trusted SHA-256 checksum, then replace the installed'
    say 'command using sudo install -m 0755 dist/homelab /usr/local/bin/homelab.'
    say 'See docs/RELEASE.md. Do not run unsigned remote code as root.'
}
app_menu() {
    local choice id
    while true; do
        detect_apps
        printf '\nEnter an application ID to update its APT packages, or 0 to return: '
        IFS= read -r choice || return 0
        [[ "$choice" == 0 ]] && return 0
        for id in "${APP_IDS[@]}"; do
            if [[ "$choice" == "$id" ]]; then break; fi
        done
        update_app "$choice" || warn 'No completed update.'
    done
}
system_menu() {
    local choice
    [[ -t 0 ]] || { fail 'Interactive menu requires a terminal. Use help for CLI commands.'; return 1; }
    while true; do
        heading 'SYSTEM MAINTENANCE'
        if (( DRY_RUN )); then say 'Mode: DRY RUN (no changes)'; else say 'Mode: Interactive'; fi
        cat <<MENU
────────────────────────────────────────
  [1] Refresh package indexes
  [2] Upgrade packages (including new dependencies)
  [3] Full package upgrade (may remove packages)
  [4] Remove unused packages (autoremove)
  [5] Clean obsolete package cache (autoclean)
  [6] Check reboot requirement
  [7] Reboot system
  [8] Check available system updates (cached)
  [0] Return to main menu
────────────────────────────────────────
MENU
        printf 'Select an option: '
        IFS= read -r choice || return 0
        case "$choice" in
            1) apt_refresh || warn 'Refresh did not complete.';;
            2) apt_upgrade || warn 'Upgrade did not complete.';;
            3) apt_full_upgrade || warn 'Full upgrade did not complete.';;
            4) apt_autoremove || warn 'Autoremove did not complete.';;
            5) apt_autoclean || warn 'Autoclean did not complete.';;
            6) reboot_status;;
            7) system_reboot || warn 'Reboot did not complete.';;
            8) apt_check || warn 'Check did not complete.';;
            0) return 0;;
            *) warn 'Invalid selection.';;
        esac
    done
}
system_command() {
    if (( $# == 0 )); then system_menu; return $?; fi
    (( $# == 1 )) || { fail 'Expected one System Maintenance command.'; return 2; }
    case "$1" in
        refresh) apt_refresh;;
        check) apt_check;;
        upgrade) apt_upgrade;;
        full-upgrade) apt_full_upgrade;;
        autoremove) apt_autoremove;;
        autoclean) apt_autoclean;;
        reboot-status) reboot_status;;
        reboot) system_reboot;;
        *) fail 'Unknown System Maintenance command. Run homelab help.'; return 2;;
    esac
}
menu() {
    local choice
    [[ -t 0 ]] || { fail 'Interactive menu requires a terminal. Use help for CLI commands.'; return 1; }
    while true; do
        heading 'HOMELAB TOOLKIT'
        printf 'By Automating | v%s\n' "$VERSION"
        printf 'OS: %s | %s\n' "$(os_field PRETTY_NAME || printf unknown)" "$(uname -m)"
        if (( DRY_RUN )); then say 'Mode: DRY RUN (no changes)'; else say 'Mode: Interactive'; fi
        cat <<MENU
────────────────────────────────────────
  [1] System maintenance
  [2] Detect and update applications
  [3] Docker container inventory
  [4] System health and diagnostics
  [5] Maintenance logs
  [6] Toolkit update information
  [7] Toggle dry-run mode
  [0] Exit
────────────────────────────────────────
Support: discord.gg/automating
MENU
        printf 'Select an option: '
        IFS= read -r choice || return 0
        case "$choice" in
            1) system_menu;;
            2) app_menu;;
            3) docker_inventory || warn 'Inventory did not complete.';;
            4) health;;
            5) show_logs;;
            6) self_update;;
            7) if (( DRY_RUN )); then DRY_RUN=0; else DRY_RUN=1; fi;;
            0) say 'Goodbye.'; return 0;;
            *) warn 'Invalid selection.';;
        esac
    done
}
main() {
    local -a args=()
    local arg
    for arg in "$@"; do
        case "$arg" in
            --dry-run) DRY_RUN=1;;
            --help|-h) args+=(help);;
            --version|-V) args+=(version);;
            --*) fail "Unknown flag: $arg"; return 2;;
            *) args+=("$arg");;
        esac
    done
    set -- "${args[@]}"
    case "${1:-menu}" in
        menu) (( $# <= 1 )) && menu;;
        system) system_command "${@:2}";;
        check) (( $# == 1 )) && apt_check;;
        refresh) (( $# == 1 )) && apt_refresh;;
        detect) (( $# == 1 )) && detect_apps;;
        update)
            case "${2:-}" in
                system) (( $# == 2 )) && apt_upgrade;;
                app) (( $# == 3 )) && update_app "$3";;
                *) fail 'Usage: homelab update system | homelab update app <id>'; return 2;;
            esac;;
        docker) (( $# == 1 )) && docker_inventory;;
        health) (( $# == 1 )) && health;;
        logs) (( $# == 1 )) && show_logs;;
        self-update) (( $# == 1 )) && self_update;;
        version) (( $# == 1 )) && say "$VERSION";;
        help) (( $# == 1 )) && usage;;
        *) fail 'Unknown command. Run homelab help.'; return 2;;
    esac
}
