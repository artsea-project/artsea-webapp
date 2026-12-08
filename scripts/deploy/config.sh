# Sourced by setup.sh. Never source the deployment env file as shell code.
write_or_check_config() {
    local origin port=$2 requested_mode=${3:-} password tmp
    origin=$(normalize_origin "${1:-}")

    if [[ -e .env.deploy || -L .env.deploy ]]; then
        [[ -f .env.deploy && ! -L .env.deploy ]] || fail '.env.deploy must be a regular file.'
        chmod 600 .env.deploy
        deploy_origin=$(sed -n 's/^ARTSEA_PUBLIC_URL=//p' .env.deploy)
        deploy_port=$(sed -n 's/^ARTSEA_HTTP_PORT=//p' .env.deploy)
        deploy_project=$(sed -n 's/^COMPOSE_PROJECT_NAME=//p' .env.deploy)
        [[ $deploy_project =~ ^artsea-[0-9a-f]{16}$ ]] || fail 'Invalid or missing Compose project name in .env.deploy.'
        password=$(sed -n 's/^ARTSEA_DB_PASSWORD=//p' .env.deploy)
        [[ -z $origin || $origin == "$deploy_origin" ]] || fail 'Edit ARTSEA_PUBLIC_URL in .env.deploy, then rerun without a URL argument.'
        [[ -z $port || $port == "$deploy_port" ]] || fail 'The port differs from the saved installation.'
        deploy_proxy_mode=$(sed -n 's/^ARTSEA_PROXY_MODE=//p' .env.deploy)
        [[ -z $requested_mode || $deploy_proxy_mode == "$requested_mode" ]] || fail 'Edit ARTSEA_PROXY_MODE in .env.deploy to change proxy mode.'
        validate_deploy_settings "$deploy_origin" "$deploy_port" "$deploy_proxy_mode"
        [[ $password =~ ^[0-9a-f]{64}$ ]] || fail 'Invalid or missing database password in .env.deploy.'
        return
    fi

    if [[ -z $origin ]]; then
        origin=$(prompt_for_origin)
        origin=$(normalize_origin "$origin")
    fi
    port=${port:-3000}
    deploy_proxy_mode=${requested_mode:-managed}
    validate_deploy_settings "$origin" "$port" "$deploy_proxy_mode"
    password=$(od -An -N32 -tx1 /dev/urandom | tr -d '[:space:]')
    [[ $password =~ ^[0-9a-f]{64}$ ]] || fail 'Could not generate the database password.'
    deploy_project=artsea-$(od -An -N8 -tx1 /dev/urandom | tr -d '[:space:]')
    [[ $deploy_project =~ ^artsea-[0-9a-f]{16}$ ]] || fail 'Could not generate the Compose project name.'
    tmp=$(mktemp .env.deploy.XXXXXXXX)
    printf 'ARTSEA_PUBLIC_URL=%s\nARTSEA_HTTP_PORT=%s\nARTSEA_DB_PASSWORD=%s\nCOMPOSE_PROJECT_NAME=%s\nARTSEA_PROXY_MODE=%s\n' \
        "$origin" "$port" "$password" "$deploy_project" "$deploy_proxy_mode" >"$tmp"
    mv -- "$tmp" .env.deploy
    deploy_origin=$origin
}

normalize_origin() {
    local origin=${1//[[:space:]]/}
    origin=${origin,,}
    [[ -z $origin || $origin == *://* ]] || origin=https://$origin
    printf '%s\n' "${origin%/}"
}

prompt_for_origin() {
    local answer
    if ! { exec 3<>/dev/tty; } 2>/dev/null; then
        fail 'No terminal is available. Pass your public HTTPS URL as an argument.'
    fi
    printf 'Public HTTPS URL (for example https://art.example.com): ' >&3
    IFS= read -r answer <&3 || fail 'No public HTTPS URL was entered.'
    printf '%s\n' "${answer%/}"
}

validate_origin_and_port() {
    local origin=$1 port=$2 origin_port
    local pattern='^https://[a-zA-Z0-9.-]+(:([1-9][0-9]{0,4}))?$'
    [[ $origin =~ $pattern ]] || fail 'Specify an HTTPS origin such as https://art.example.com (no path).'
    origin_port=${BASH_REMATCH[2]:-443}
    (( origin_port <= 65535 )) || fail 'The HTTPS origin port must be between 1 and 65535.'
    [[ $port =~ ^[1-9][0-9]{0,4}$ ]] && (( port <= 65535 )) || fail 'The loopback port must be between 1 and 65535.'
}

validate_deploy_settings() {
    local origin=$1 port=$2 mode=$3
    [[ $mode == managed || $mode == external ]] || fail 'ARTSEA_PROXY_MODE must be managed or external.'
    validate_origin_and_port "$origin" "$port"
    if [[ $mode == managed ]]; then
        valid_caddy_origin "$origin" || fail 'Managed HTTPS needs a lowercase public domain (no explicit port).'
    fi
}

valid_caddy_origin() {
    local label='[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?'
    local pattern="^https://($label\\.)+[a-z]($label)?$"
    [[ $1 =~ $pattern && ${#1} -le 261 ]]
}
