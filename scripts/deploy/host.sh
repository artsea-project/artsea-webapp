# Sourced by setup.sh. Do not reinstall Docker on an existing host.
admin() {
    if (( EUID == 0 )); then
        "$@"
    else
        command -v sudo >/dev/null || fail 'Run as root or install sudo for privileged host operations.'
        sudo "$@"
    fi
}

install_docker() {
    local installer
    command -v curl >/dev/null || fail 'Install curl before running setup.'
    installer=$(mktemp) || fail 'Could not create a temporary file for the Docker installer.'
    # Download the entire script before executing it as root, even if curl fails mid-transfer.
    if ! curl -qfsSL --proto '=https' --proto-redir '=https' --output "$installer" https://get.docker.com; then
        rm -f -- "$installer"
        fail 'Could not download the Docker installer from get.docker.com.'
    fi
    if ! admin sh "$installer"; then
        rm -f -- "$installer"
        fail 'Docker installation failed. Install Docker Engine, Compose and Buildx manually, then rerun setup.'
    fi
    rm -f -- "$installer"
}

ensure_docker() {
    command -v docker >/dev/null || install_docker
    command -v docker >/dev/null || fail 'The Docker CLI is missing after installation.'

    docker_cmd=(docker)
    if ! docker info >/dev/null 2>&1; then
        if (( EUID != 0 )); then
            command -v sudo >/dev/null || fail 'Docker is not accessible and sudo is unavailable.'
            docker_cmd=(sudo docker)
        fi
        if ! "${docker_cmd[@]}" info >/dev/null 2>&1; then
            if command -v systemctl >/dev/null; then
                admin systemctl enable --now docker || fail 'Could not start the Docker service.'
            fi
            "${docker_cmd[@]}" info >/dev/null || fail 'The Docker daemon is unavailable.'
        fi
    fi

    local options
    options=$("${docker_cmd[@]}" compose up --help 2>/dev/null) && [[ $options == *--wait-timeout* ]] ||
        fail 'Install Docker Compose with support for up --wait-timeout, then rerun setup.'
    "${docker_cmd[@]}" buildx version >/dev/null 2>&1 || fail 'Install Docker Buildx, then rerun setup.'
}
