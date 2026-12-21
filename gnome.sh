#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

readonly -a GNOME_PACKAGES=(
    gnome-tweaks
    gnome-shell-extension-dash-to-dock
    gnome-shell-extension-appindicator
    gnome-shell-extension-gpaste
)

readonly -a GNOME_EXTENSIONS_DISABLE=(
    background-logo@fedorahosted.org
)

readonly -a GNOME_EXTENSIONS_ENABLE=(
    dash-to-dock@micxgx.gmail.com
    appindicatorsupport@rgcjonas.gmail.com
    GPaste@gnome-shell-extensions.gnome.org
)

readonly -a DASH_TO_DOCK_SETTINGS=(
    "dock-position|'BOTTOM'"
    "dock-fixed|false"
    "autohide-in-fullscreen|true"
    "disable-overview-on-startup|true"
)

apply_gsettings_table() {
    local entry schema key value
    for entry in "$@"; do
        IFS='|' read -r schema key value <<< "$entry"
        gsettings set "$schema" "$key" "$value" || warn "Could not apply $schema $key"
    done
}

apply_dash_to_dock_settings() {
    local schema="org.gnome.shell.extensions.dash-to-dock"
    local system_schemadir="/usr/share/gnome-shell/extensions/dash-to-dock@micxgx.gmail.com/schemas"
    local user_schemadir="$HOME/.local/share/gnome-shell/extensions/dash-to-dock@micxgx.gmail.com/schemas"
    local -a gsettings_args=()

    if [[ -d "$system_schemadir" ]]; then
        gsettings_args=(--schemadir "$system_schemadir")
    elif [[ -d "$user_schemadir" ]]; then
        gsettings_args=(--schemadir "$user_schemadir")
    elif ! gsettings list-schemas 2>/dev/null | grep -qx "$schema"; then
        warn "Schema $schema not found; skipping dash-to-dock settings."
        return 0
    fi

    local entry key value
    for entry in "${DASH_TO_DOCK_SETTINGS[@]}"; do
        IFS='|' read -r key value <<< "$entry"
        gsettings "${gsettings_args[@]}" set "$schema" "$key" "$value" || warn "Could not apply $schema $key"
    done
}

main() {
    local wallpaper_dst="$HOME/.local/share/backgrounds/wallpapergnome.jpg"
    local wallpaper_uri="file://$wallpaper_dst"

    log "Installing GNOME packages and extensions..."
    install_dnf_packages "${GNOME_PACKAGES[@]}"

    log "Installing Gruvbox wallpaper..."
    sync_file "$SCRIPT_DIR/asset/wallpapergnome.jpg" "$wallpaper_dst"

    if command -v gsettings >/dev/null 2>&1; then
        log "Applying GNOME theme, peripherals, WM, and Nautilus settings..."
        local -a gnome_settings=(
            "org.gnome.desktop.interface|color-scheme|'prefer-dark'"
            "org.gnome.desktop.interface|accent-color|'yellow'"
            "org.gnome.desktop.background|picture-uri|'$wallpaper_uri'"
            "org.gnome.desktop.background|picture-uri-dark|'$wallpaper_uri'"
            "org.gnome.desktop.background|picture-options|'zoom'"
            "org.gnome.desktop.peripherals.mouse|accel-profile|'flat'"
            "org.gnome.desktop.peripherals.mouse|speed|0.0"
            "org.gnome.desktop.peripherals.touchpad|natural-scroll|false"
            "org.gnome.desktop.wm.preferences|button-layout|'appmenu:minimize,maximize,close'"
            "org.gnome.desktop.wm.preferences|audible-bell|false"
            "org.gnome.nautilus.preferences|default-folder-viewer|'list-view'"
            "org.gnome.nautilus.list-view|use-tree-view|true"
            "org.gnome.nautilus.preferences|open-folder-on-dnd-hover|false"
            "org.gnome.nautilus.preferences|click-policy|'double'"
            "org.gtk.Settings.FileChooser|sort-directories-first|true"
            "org.gtk.gtk4.Settings.FileChooser|sort-directories-first|true"
        )
        apply_gsettings_table "${gnome_settings[@]}"
    else
        warn "gsettings not found; skipping GNOME schema configuration."
    fi

    if command -v gnome-extensions >/dev/null 2>&1; then
        log "Configuring GNOME Shell extensions..."
        local ext
        for ext in "${GNOME_EXTENSIONS_DISABLE[@]}"; do
            gnome-extensions disable "$ext" || true
        done
        for ext in "${GNOME_EXTENSIONS_ENABLE[@]}"; do
            gnome-extensions enable "$ext" || true
        done
    else
        warn "gnome-extensions not found; skipping extension activation."
    fi

    if command -v gsettings >/dev/null 2>&1; then
        log "Applying dash-to-dock settings..."
        apply_dash_to_dock_settings
    fi
}

main "$@"
