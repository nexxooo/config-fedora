#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

readonly -a SWAY_PACKAGES=(
    sway
    swaybg
    swayidle
    swaylock
    waybar
    wofi
    wlogout
    grim
    slurp
    wl-clipboard
    cliphist
    blueman
    bluez
    pavucontrol
    wireplumber
    pulseaudio-utils
    power-profiles-daemon
    NetworkManager-tui
    libnotify
    brightnessctl
    playerctl
    polkit
    xdg-desktop-portal-wlr
    procps-ng
)

readonly -a SWAY_CONFIG_DIRS=(
    sway
    waybar
    wofi
    swaync
    swaylock
    wlogout
    yazi
)

readonly -a SWAY_SERVICES=(
    bluetooth.service
    power-profiles-daemon.service
)

install_copr_packages() {
    log "Enabling COPR lihaohong/yazi and installing yazi..."
    enable_copr "lihaohong/yazi"
    install_dnf_packages yazi

    log "Installing SwayNotificationCenter..."
    if ! dnf info SwayNotificationCenter >/dev/null 2>&1; then
        enable_copr "erikreider/SwayNotificationCenter"
    fi
    install_dnf_packages SwayNotificationCenter
}

sync_sway_configs() {
    log "Syncing Sway dotfiles..."
    local dir
    for dir in "${SWAY_CONFIG_DIRS[@]}"; do
        sync_dir "$SCRIPT_DIR/$dir" "$HOME/.config/$dir"
    done

    shopt -s nullglob
    local -a waybar_scripts=("$HOME/.config/waybar/scripts"/*.sh)
    shopt -u nullglob
    if ((${#waybar_scripts[@]} > 0)); then
        chmod +x "${waybar_scripts[@]}"
    fi
}

enable_services() {
    if ! command -v systemctl >/dev/null 2>&1; then
        warn "systemctl not found; skipping service activation."
        return 0
    fi

    log "Enabling Sway supporting services..."
    local service
    for service in "${SWAY_SERVICES[@]}"; do
        sudo systemctl enable --now "$service" || warn "Could not enable $service"
    done
}

main() {
    log "Installing Sway packages..."
    install_dnf_packages "${SWAY_PACKAGES[@]}"
    install_copr_packages
    sync_sway_configs
    enable_services
}

main "$@"
