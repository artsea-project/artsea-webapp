#!/bin/sh
set -eu

fail() { printf 'ArtSea install: %s\n' "$*" >&2; exit 1; }

main() {
    [ "$(uname -s)" = Linux ] || fail 'The installer requires Linux.'
    [ "$#" -eq 0 ] || fail 'This installer takes no arguments.'
    command -v git >/dev/null || fail 'Install Git with your package manager, then rerun the installer.'

    repo=https://github.com/artsea-project/artsea-webapp.git
    umask 077
    base=${XDG_DATA_HOME:-"$HOME/.local/share"}
    target=$base/artsea
    mkdir -p -- "$base"
    if [ ! -e "$target" ] && [ ! -L "$target" ]; then
        temp=$(mktemp -d "$base/.artsea-install.XXXXXXXX")
        trap 'rm -rf -- "$temp"' EXIT
        trap 'exit 1' HUP INT TERM
        GIT_TERMINAL_PROMPT=0 git clone --depth 1 --branch main --single-branch -- "$repo" "$temp/source" ||
            fail 'Could not clone ArtSea from GitHub.'
        [ -f "$temp/source/scripts/setup.sh" ] || fail 'The main branch does not contain scripts/setup.sh.'
        # Do not replace an installation created by a concurrent bootstrap.
        mv -nT -- "$temp/source" "$target" || fail "Could not move the checkout to $target."
    fi

    [ ! -L "$target" ] && [ -d "$target/.git" ] && [ -f "$target/scripts/setup.sh" ] &&
        [ "$(git -C "$target" config --local --get remote.origin.url)" = "$repo" ] ||
        fail "$target is not an ArtSea GitHub checkout. It was left untouched."
    bash "$target/scripts/setup.sh"
}

main "$@"
