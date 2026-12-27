# shellcheck shell=bash
usage() {
    cat <<HELP
Homelab Toolkit $VERSION | by Automating

Usage: homelab [--dry-run] [command]

  menu                 Interactive maintenance menu (default)
  check                Simulate system updates using cached APT indexes
  refresh              Refresh APT indexes (root; no packages installed)
  detect               Detect known applications
  update system        Refresh, simulate and apply safe APT upgrades
  update app <id>      Upgrade detected APT-managed application packages
  docker               List Docker containers (no updates)
  health               Show system health
  logs                 View maintenance action logs
  self-update          Explain the verified-bundle update workflow
  version              Show the toolkit version
  help                 Show this help

--dry-run never refreshes indexes, installs packages, or creates logs.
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
  [1] Check available system updates
  [2] Refresh package indexes
  [3] Update system packages
  [4] Detect and update applications
  [5] Docker container inventory
  [6] System health and diagnostics
  [7] Maintenance logs
  [8] Toolkit update information
  [9] Toggle dry-run mode
  [0] Exit
────────────────────────────────────────
Support: discord.gg/automating
MENU
        printf 'Select an option: '
        IFS= read -r choice || return 0
        case "$choice" in
            1) apt_check || warn 'Check did not complete.';;
            2) apt_refresh || warn 'Refresh did not complete.';;
            3) apt_upgrade || warn 'Update did not complete.';;
            4) app_menu;;
            5) docker_inventory || warn 'Inventory did not complete.';;
            6) health;;
            7) show_logs;;
            8) self_update;;
            9) if (( DRY_RUN )); then DRY_RUN=0; else DRY_RUN=1; fi;;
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
