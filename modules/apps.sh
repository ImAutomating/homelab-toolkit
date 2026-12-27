# shellcheck shell=bash
# Fixed, explicit allowlist. Package names are never taken from user input.
# Each adapter can later implement detect, plan, update and verify separately.
APP_IDS=(docker cloudflared nginx redis database pterodactyl-wings pterodactyl-panel nextcloud-aio immich vaultwarden uptime-kuma zipline portainer tailscale)
app_label() {
    case "$1" in
        docker) say 'Docker Engine';; cloudflared) say 'Cloudflare Tunnel';;
        nginx) say 'Nginx';; redis) say 'Redis';; database) say 'MariaDB / MySQL';;
        pterodactyl-wings) say 'Pterodactyl Wings';; pterodactyl-panel) say 'Pterodactyl Panel';;
        nextcloud-aio) say 'Nextcloud AIO';; immich) say 'Immich';;
        vaultwarden) say 'Vaultwarden';; uptime-kuma) say 'Uptime Kuma';;
        zipline) say 'Zipline';; portainer) say 'Portainer';; tailscale) say 'Tailscale';;
        *) return 1;;
    esac
}
app_packages() {
    case "$1" in
        docker) printf '%s\n' docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin docker.io docker-compose-v2 containerd;;
        cloudflared) say cloudflared;;
        nginx) printf '%s\n' nginx nginx-core nginx-full nginx-light;;
        redis) printf '%s\n' redis-server redis-tools;;
        database) printf '%s\n' mariadb-server mysql-server;;
        tailscale) say tailscale;;
        *) return 1;;
    esac
}
pkg_installed() {
    [[ "$(dpkg-query -W -f='${Status}' -- "$1" 2>/dev/null)" == 'install ok installed' ]]
}
installed_packages() {
    local pkg
    while IFS= read -r pkg; do
        [[ -n "$pkg" ]] && pkg_installed "$pkg" && say "$pkg"
    done < <(app_packages "$1")
}
docker_images() {
    has docker || return 1
    docker ps -a --format '{{.Image}}' 2>/dev/null
}
app_detect() {
    local id="$1" images="${2:-}" packages
    packages="$(installed_packages "$id")"
    [[ -n "$packages" ]] && return 0
    case "$id" in
        docker) has docker;;
        cloudflared) has cloudflared;;
        nginx) has nginx;;
        redis) has redis-server;;
        database) has mariadbd || has mysqld;;
        tailscale) has tailscale;;
        pterodactyl-wings) has wings || [[ -x /usr/local/bin/wings ]];;
        pterodactyl-panel) [[ -f /var/www/pterodactyl/artisan ]];;
        nextcloud-aio) grep -Eiq '(^|/)nextcloud/all-in-one([:@]|$)|(^|/)nextcloud-aio-mastercontainer([:@]|$)' <<< "$images";;
        immich) grep -Eiq '(^|/)immich-server([:@]|$)' <<< "$images";;
        vaultwarden) grep -Eiq '(^|/)vaultwarden/server([:@]|$)' <<< "$images";;
        uptime-kuma) grep -Eiq '(^|/)uptime-kuma([:@]|$)' <<< "$images" || [[ -f /opt/uptime-kuma/package.json ]];;
        zipline) grep -Eiq '(^|/)zipline([:@]|$)' <<< "$images";;
        portainer) grep -Eiq '(^|/)portainer-(ce|ee)([:@]|$)' <<< "$images";;
        *) return 1;;
    esac
}
app_mode() {
    local packages
    packages="$(installed_packages "$1")"
    case "$1" in
        docker|cloudflared|nginx|redis|tailscale)
            if supported_apt && [[ -n "$packages" ]]; then say 'APT update'; else say 'Manual only'; fi;;
        *) say 'Manual only';;
    esac
}
detect_apps() {
    local id images mode found=0
    heading 'Detected applications'
    if ! images="$(docker_images)"; then
        images=''
        if has docker; then warn 'Docker inventory unavailable: check daemon access.'; fi
    fi
    for id in "${APP_IDS[@]}"; do
        if app_detect "$id" "$images"; then
            mode="$(app_mode "$id")"
            printf '%-24s %-22s %s\n' "$(app_label "$id")" "$id" "$mode"
            found=1
        fi
    done
    (( found )) || say 'No supported application signatures detected.'
    say 'Detection is best-effort; custom installations may not appear.'
}
update_app() {
    local id="$1" mode
    local -a packages=()
    app_label "$id" >/dev/null || { fail 'Unknown application ID. Run detect.'; return 1; }
    mode="$(app_mode "$id")"
    [[ "$mode" == 'APT update' ]] || { fail 'No supported automatic update adapter for this installation. Use upstream instructions.'; return 1; }
    mapfile -t packages < <(installed_packages "$id")
    (( ${#packages[@]} )) || { fail 'No matching installed package.'; return 1; }
    heading "Update $(app_label "$id")"
    apt_upgrade "${packages[@]}"
}
docker_inventory() {
    heading 'Docker container inventory (read-only)'
    has docker || { fail 'Docker command not found.'; return 1; }
    docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}' || return 1
    say 'Container updates are not automatic in this alpha. Use the application-specific upstream procedure.'
}
