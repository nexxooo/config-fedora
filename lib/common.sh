#!/usr/bin/env bash

log() {
    printf '[info] %s\n' "$*"
}

warn() {
    printf '[warn] %s\n' "$*" >&2
}

die() {
    printf '[error] %s\n' "$*" >&2
    exit 1
}

sync_dir() {
    local src="$1"
    local dst="$2"
    [[ -d "$src" ]] || die "Source directory not found: $src"
    mkdir -p "$dst"
    cp -a "$src"/. "$dst"/
}

sync_file() {
    local src="$1"
    local dst="$2"
    [[ -f "$src" ]] || die "Source file not found: $src"
    mkdir -p "$(dirname "$dst")"
    cp -a "$src" "$dst"
}

read_package_list() {
    local file="$1"
    [[ -f "$file" ]] || die "Package list not found: $file"
    sed -e 's/#.*$//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e '/^$/d' "$file"
}

install_dnf_packages() {
    if (($# == 0)); then
        return 0
    fi
    sudo dnf install -y "$@"
}

enable_copr() {
    local repo="$1"
    sudo dnf copr enable -y "$repo"
}

clone_or_update_repo() {
    local url="$1"
    local dest="$2"
    shift 2
    if [[ -d "$dest/.git" ]]; then
        git -C "$dest" pull --ff-only || warn "Could not update $dest; keeping existing checkout."
    elif [[ -d "$dest" ]]; then
        log "Keeping existing directory $dest"
    else
        mkdir -p "$(dirname "$dest")"
        git clone "$@" "$url" "$dest"
    fi
}
