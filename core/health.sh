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
        warn 'A reboot is recommended by the operating system; the toolkit will not reboot.'
    fi
}

preflight() {
    local free_kib audit
    free_kib="$(df -Pk /var | awk 'NR==2 {print $4}')" || return 1
    if [[ ! "$free_kib" =~ ^[0-9]+$ ]] || (( free_kib < 1048576 )); then
        fail 'At least 1 GiB of free space on /var is required as a basic safety floor.'
        return 1
    fi
    audit="$(dpkg --audit)" || { fail 'Unable to inspect dpkg state.'; return 1; }
    if [[ -n "$audit" ]]; then
        say "$audit"
        fail 'Unfinished or broken package operations detected. Resolve manually first.'
        return 1
    fi
    apt-get check || { fail 'APT dependency check failed.'; return 1; }
}
