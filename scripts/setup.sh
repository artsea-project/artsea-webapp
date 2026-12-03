#!/usr/bin/env bash
set -euo pipefail

if [[ ${1:-} == --help ]]; then
    printf '%s\n' 'Usage: bash scripts/setup.sh [--external-proxy] [https://public-origin [loopback-port]]'
    exit 0
fi

fail() { printf 'ArtSea setup: %s\n' "$*" >&2; exit 1; }
[[ $(uname -s) == Linux ]] || fail 'The installer requires Linux.'
proxy_mode=
if [[ ${1:-} == --external-proxy ]]; then
    proxy_mode=external
    shift
fi
(( $# <= 2 )) || fail 'See --help for usage.'

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
source scripts/deploy/host.sh
source scripts/deploy/config.sh
source scripts/deploy/caddy.sh

umask 077
command -v flock >/dev/null || fail 'Install flock (usually in util-linux) and rerun setup.'
exec 9>.artsea-setup.lock
flock -n 9 || fail 'Another ArtSea setup is already running in this directory.'

write_or_check_config "${1:-}" "${2:-}" "$proxy_mode"
ensure_docker

# The private file is the source of truth, even if the caller has exported these names.
unset ARTSEA_PUBLIC_URL ARTSEA_HTTP_PORT ARTSEA_DB_PASSWORD COMPOSE_PROJECT_NAME
compose_files=(-f docker-compose.prod.yml)
if [[ $deploy_proxy_mode == managed ]]; then
    compose_files+=(-f docker-compose.caddy.yml)
fi
compose() {
    "${docker_cmd[@]}" compose --env-file "${compose_env_file:-.env.deploy}" "${compose_files[@]}" "$@"
}

start_artsea() {
    compose up --detach --wait --wait-timeout 180
}

restore_previous_domain() {
    local previous_env
    previous_env=$(mktemp) || return 1
    if sed "s|^ARTSEA_PUBLIC_URL=.*$|ARTSEA_PUBLIC_URL=$caddy_previous_origin|" .env.deploy > "$previous_env" &&
        compose_env_file=$previous_env compose up --detach --wait --wait-timeout 180 --no-deps app; then
        rm -f -- "$previous_env"
        write_caddy_config "$caddy_previous_origin"
    else
        rm -f -- "$previous_env"
        return 1
    fi
}

public_app_healthy() {
    curl -qfsS --noproxy '*' --proto '=https' --max-time 10 -- "$deploy_origin/api/health/db" >/dev/null
}

if [[ $deploy_proxy_mode == managed ]]; then
    prepare_caddy
    if [[ -n $caddy_previous_origin && $caddy_previous_origin != "$deploy_origin" ]]; then
        write_caddy_config "$caddy_previous_origin" "$deploy_origin" || fail 'Could not configure Caddy for the new domain.'
        if ! wait_for_caddy_https "$deploy_origin"; then
            write_caddy_config "$caddy_previous_origin" || fail 'Could not remove the unverified domain from Caddy. App configuration was not changed.'
            fail 'New HTTPS endpoint is not ready. Check DNS and inbound ports 80/443, then rerun. The app was not restarted.'
        fi
        if ! compose up --detach --wait --wait-timeout 180 --no-deps app ||
            ! public_app_healthy ||
            ! write_caddy_config "$deploy_origin"; then
            restore_previous_domain || fail 'Domain switch failed and automatic rollback did not complete. Check the app and Caddy logs.'
            fail "Domain switch failed. Restored $caddy_previous_origin. The new URL remains in .env.deploy so you can retry."
        fi
    else
        write_caddy_config "$deploy_origin" || fail 'Caddy did not start or reload. Check the Compose logs and whether ports 80 or 443 are in use.'
        start_artsea || fail 'Services did not become healthy. Check the Compose logs.'
        wait_for_caddy_https "$deploy_origin" && public_app_healthy || fail 'ArtSea is running locally, but public HTTPS is not ready. Check DNS and inbound ports 80/443, then rerun setup.'
    fi
    printf '\nArtSea is ready at %s. First-login status:\n' "$deploy_origin"
else
    start_artsea || fail 'Services did not become healthy. Check the Compose logs.'
    printf '\n%s\n' 'ArtSea is healthy behind the local proxy port. First-login status:'
fi
compose exec -T app npm --silent run auth:first-login
