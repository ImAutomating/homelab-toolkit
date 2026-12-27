# shellcheck shell=bash
health() {
    heading 'System health'
    printf 'OS: %s\n' "$(os_field PRETTY_NAME || printf unknown)"
    printf 'Kernel: %s | Architecture: %s\n' "$(uname -r)" "$(uname -m)"
    uptime || warn 'Uptime unavailable.'
    heading 'Disk usage'
    df -h / /var /boot 2>/dev/null || warn 'Some mount information unavailable.'
    if has free; then heading 'Memory'; free -h; fi
    if has systemctl && [[ -d /run/systemd/system ]]; then
        heading 'Failed systemd units'
        systemctl --failed --no-pager || warn 'Failed-unit check unavailable.'
    fi
    if [[ -e /var/run/reboot-required ]]; then
        warn 'A reboot is recommended by the operating system. No automatic reboot will be performed.'
    fi
}

preflight() {
    local free_kib
    free_kib="$(df -Pk /var | awk 'NR==2 {print $4}')" || return 1
    if [[ ! "$free_kib" =~ ^[0-9]+$ ]] || (( free_kib < 1048576 )); then
        fail 'At least 1 GiB of free space on /var is required as a basic safety floor.'
        return 1
    fi
    package_preflight
}

package_preflight() {
    local audit
    audit="$(dpkg --audit)" || { fail 'Unable to inspect dpkg state.'; return 1; }
    if [[ -n "$audit" ]]; then
        say "$audit"
        fail 'Unfinished or broken package operations detected. Resolve manually first.'
        return 1
    fi
    apt-get check || { fail 'APT dependency check failed.'; return 1; }
}

reboot_status() {
    heading 'Reboot status'
    if [[ -e /run/reboot-required ]]; then
        warn 'The operating system recommends a reboot.'
        if [[ -r /run/reboot-required.pkgs ]]; then
            say 'Packages reporting a reboot requirement:'
            cat /run/reboot-required.pkgs
        fi
    else
        say 'No operating system reboot-required marker found.'
        say 'Not all distributions or packages produce this marker; absence is not proof that a reboot is unnecessary.'
    fi
}

systemd_available() { has systemctl && [[ -d /run/systemd/system ]]; }

system_reboot() {
    require_apt || return 1
    if (( DRY_RUN )); then
        say '[dry-run] Would request a reboot using systemctl reboot (on a supported systemd host).'
        return 0
    fi
    require_root || return 1
    require_interactive || return 1
    systemd_available || { fail 'Reboot requires a supported host running systemd.'; return 1; }
    reboot_status
    warn 'This will interrupt all services and disconnect active SSH sessions. Confirm that you have console access.'
    confirm 'Reboot this machine now?' || { say 'Cancelled. System not rebooted.'; return 1; }
    start_log || return 1
    logged systemctl reboot || { fail 'Reboot request failed.'; return 1; }
    say 'Reboot requested.'
}
