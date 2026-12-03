# Sourced by setup.sh. Mount the directory so atomic file replacements reach Caddy.
caddy_dir=.artsea-caddy
caddyfile=$caddy_dir/Caddyfile

prepare_caddy() {
    local marker owner active
    command -v curl >/dev/null || fail 'Install curl to verify the HTTPS endpoint.'
    caddy_previous_origin=
    [[ ! -L $caddy_dir && ! -L $caddyfile ]] || fail 'The generated Caddy configuration must not use symlinks.'
    mkdir -p -- "$caddy_dir"
    if [[ -e $caddyfile ]]; then
        [[ -f $caddyfile ]] || fail 'The generated Caddyfile must be a regular file.'
        IFS=' ' read -r marker owner active < "$caddyfile" || fail 'Could not read the generated Caddyfile.'
        [[ $marker == '#' && $owner == "artsea:$deploy_project" ]] && valid_caddy_origin "$active" ||
            fail 'The generated Caddyfile does not belong to this installation.'
        caddy_previous_origin=$active
    fi
}

caddy_site_block() {
    # Do not log request paths: the first-login URL contains a private token.
    printf '%s {\n    respond /.well-known/artsea-setup "%s" 200\n    reverse_proxy app:3000\n}\n' \
        "$1" "$deploy_project"
}

write_caddy_config() {
    local active=$1 candidate=${2:-} tmp previous running
    tmp=$(mktemp "$caddy_dir/.candidate.XXXXXXXX") || return 1
    if ! {
        printf '# artsea:%s %s\n' "$deploy_project" "$active"
        caddy_site_block "$active"
        if [[ -n $candidate ]]; then caddy_site_block "$candidate"; fi
    } > "$tmp"; then
        rm -f -- "$tmp"
        return 1
    fi
    if cmp -s "$tmp" "$caddyfile"; then
        rm -f -- "$tmp"
        compose up --detach --no-deps caddy
        return
    fi
    if ! compose run --rm --no-deps -T caddy caddy validate --config "/etc/caddy/${tmp##*/}" --adapter caddyfile; then
        rm -f -- "$tmp"
        return 1
    fi

    previous="$tmp.previous"
    if [[ -f $caddyfile ]] && ! cp -- "$caddyfile" "$previous"; then
        rm -f -- "$tmp"
        return 1
    fi
    running=$(compose ps --status running -q caddy) || return 1
    mv -fT -- "$tmp" "$caddyfile" || return 1
    if [[ -n $running ]]; then
        if compose exec -T caddy caddy reload --config /etc/caddy/Caddyfile --adapter caddyfile; then
            rm -f -- "$previous"
            return 0
        fi
    elif compose up --detach --no-deps caddy; then
        rm -f -- "$previous"
        return 0
    fi

    # A rejected reload leaves the last working config active; restore it on disk too.
    if [[ -f $previous ]]; then
        mv -fT -- "$previous" "$caddyfile" || fail 'Could not restore the previous Caddyfile.'
    else
        rm -f -- "$caddyfile" || fail 'Could not remove the failed Caddyfile.'
    fi
    return 1
}

wait_for_caddy_https() {
    local origin=$1 attempt response
    printf 'Checking trusted HTTPS at %s ...\n' "$origin"
    for ((attempt=1; attempt<=12; attempt++)); do
        if response=$(curl -qfsS --noproxy '*' --proto '=https' --max-time 4 -- "$origin/.well-known/artsea-setup" 2>/dev/null) &&
            [[ $response == "$deploy_project" ]]; then
            return 0
        fi
        if (( attempt < 12 )); then sleep 3; fi
    done
    return 1
}
