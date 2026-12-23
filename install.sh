#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

readonly NERD_FONT_URL="https://github.com/ryanoasis/nerd-fonts/releases/download/v3.4.0/JetBrainsMono.zip"
readonly FLATHUB_REPO_URL="https://dl.flathub.org/repo/flathub.flatpakrepo"
readonly OH_MY_ZSH_INSTALL_URL="https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh"
readonly POWERLEVEL10K_URL="https://github.com/romkatv/powerlevel10k.git"

readonly -a FLATPAK_APPS=(
    app.zen_browser.zen
    com.spotify.Client
    md.obsidian.Obsidian
    com.mattjakeman.ExtensionManager
)

readonly -a ZSH_PLUGINS=(
    "zsh-autosuggestions|https://github.com/zsh-users/zsh-autosuggestions.git"
    "zsh-syntax-highlighting|https://github.com/zsh-users/zsh-syntax-highlighting.git"
    "zsh-completions|https://github.com/zsh-users/zsh-completions.git"
    "zsh-history-substring-search|https://github.com/zsh-users/zsh-history-substring-search.git"
)

readonly -a CORE_CONFIG_DIRS=(
    kitty
    fastfetch
    nvim
    yazi
)

usage() {
    cat <<'EOF'
Usage: ./install.sh [OPTIONS]

Options:
  --wm <gnome|sway|none>  Window manager to configure (skips interactive prompt)
  --no-antigravity        Skip Antigravity installation and config sync
  --no-reboot             Skip reboot prompt at the end
  -y, --yes               Run non-interactively (skips prompts and reboot)
  -h, --help              Show this help message
EOF
}

wm_choice=""
run_antigravity=true
no_reboot=false
assume_yes=false

parse_args() {
    while (($# > 0)); do
        case "$1" in
            --wm)
                (($# >= 2)) || die "Missing value for --wm (expected: gnome, sway, or none)"
                wm_choice="$2"
                shift 2
                ;;
            --wm=*)
                wm_choice="${1#--wm=}"
                shift
                ;;
            --no-antigravity)
                run_antigravity=false
                shift
                ;;
            --no-reboot)
                no_reboot=true
                shift
                ;;
            -y|--yes)
                assume_yes=true
                shift
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            *)
                die "Unknown option: $1 (use --help for usage)"
                ;;
        esac
    done

    if [[ -n "$wm_choice" ]]; then
        case "$wm_choice" in
            gnome|sway|none) ;;
            *) die "Invalid --wm value: $wm_choice (expected: gnome, sway, or none)" ;;
        esac
    fi
}

install_rpmfusion() {
    local fedora_version
    fedora_version="$(rpm -E %fedora)"
    local -a missing_repos=()

    if ! rpm -q rpmfusion-free-release >/dev/null 2>&1; then
        missing_repos+=("https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-${fedora_version}.noarch.rpm")
    fi

    if ! rpm -q rpmfusion-nonfree-release >/dev/null 2>&1; then
        missing_repos+=("https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-${fedora_version}.noarch.rpm")
    fi

    if ((${#missing_repos[@]} == 0)); then
        log "RPM Fusion repositories already installed."
        return 0
    fi

    log "Installing RPM Fusion repositories..."
    install_dnf_packages "${missing_repos[@]}"
}

install_flatpaks() {
    log "Configuring Flathub and installing Flatpak applications..."
    flatpak remote-add --if-not-exists flathub "$FLATHUB_REPO_URL"
    flatpak install -y flathub "${FLATPAK_APPS[@]}"
}

install_nerd_font() {
    local font_dir="$HOME/.local/share/fonts/JetBrainsMono"

    if compgen -G "$font_dir/*.ttf" >/dev/null 2>&1; then
        log "JetBrainsMono Nerd Font already installed in $font_dir."
        return 0
    fi

    log "Installing JetBrainsMono Nerd Font..."
    (
        local tmp_zip
        tmp_zip="$(mktemp)"
        trap 'rm -f "$tmp_zip"' EXIT

        mkdir -p "$font_dir"
        curl -fsSL "$NERD_FONT_URL" -o "$tmp_zip"
        unzip -oq "$tmp_zip" -d "$font_dir"
    )
    fc-cache -f
}

configure_zsh() {
    local target_user="${USER:-$(id -un)}"
    local zsh_path
    zsh_path="$(command -v zsh || true)"

    if [[ -n "$zsh_path" ]]; then
        local current_shell
        current_shell="$(getent passwd "$target_user" 2>/dev/null | cut -d: -f7 || true)"
        current_shell="${current_shell:-${SHELL:-}}"

        if [[ "$(basename -- "$current_shell")" != "zsh" ]]; then
            log "Changing default shell to $zsh_path..."
            if command -v chsh >/dev/null 2>&1; then
                sudo chsh -s "$zsh_path" "$target_user"
            else
                sudo usermod -s "$zsh_path" "$target_user"
            fi
        else
            log "Default shell is already zsh."
        fi
    else
        warn "zsh binary not found; skipping shell change."
    fi

    if [[ ! -d "$HOME/.oh-my-zsh" ]]; then
        log "Installing Oh My Zsh..."
        RUNZSH=no CHSH=no KEEP_ZSHRC=yes sh -c "$(curl -fsSL "$OH_MY_ZSH_INSTALL_URL")" "" --unattended
    else
        log "Oh My Zsh already installed."
    fi

    log "Installing Zsh plugins..."
    local zsh_custom="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"
    local entry plugin_name plugin_url
    for entry in "${ZSH_PLUGINS[@]}"; do
        IFS='|' read -r plugin_name plugin_url <<< "$entry"
        clone_or_update_repo "$plugin_url" "$zsh_custom/plugins/$plugin_name"
    done

    log "Installing Powerlevel10k..."
    clone_or_update_repo "$POWERLEVEL10K_URL" "$HOME/powerlevel10k" --depth=1
}

sync_core_dotfiles() {
    log "Syncing core dotfiles..."
    local dir
    for dir in "${CORE_CONFIG_DIRS[@]}"; do
        sync_dir "$SCRIPT_DIR/$dir" "$HOME/.config/$dir"
    done
    sync_file "$SCRIPT_DIR/.zshrc" "$HOME/.zshrc"
    sync_file "$SCRIPT_DIR/bin/java-to-puml" "$HOME/.local/bin/java-to-puml"
    chmod +x "$HOME/.local/bin/java-to-puml"
}

install_theme_switcher() {
    log "Installing theme switcher..."
    sync_dir "$SCRIPT_DIR/themes" "$HOME/.local/share/dotfiles-themes"
    sync_file "$SCRIPT_DIR/bin/theme-switch" "$HOME/.local/bin/theme-switch"
    chmod +x "$HOME/.local/bin/theme-switch"
    THEME_SWITCH_NO_RELOAD=1 "$HOME/.local/bin/theme-switch" "$("$HOME/.local/bin/theme-switch" --current)"
}

run_antigravity_setup() {
    if [[ "$run_antigravity" != true ]]; then
        log "Skipping Antigravity setup (--no-antigravity)."
        return 0
    fi

    if [[ -x "$SCRIPT_DIR/antigravity.sh" ]]; then
        "$SCRIPT_DIR/antigravity.sh"
    elif [[ -f "$SCRIPT_DIR/antigravity.sh" ]]; then
        bash "$SCRIPT_DIR/antigravity.sh"
    else
        warn "Antigravity script not found at $SCRIPT_DIR/antigravity.sh; skipping."
    fi
}

select_and_configure_wm() {
    if [[ -z "$wm_choice" ]]; then
        if [[ "$assume_yes" == true ]]; then
            wm_choice="none"
        else
            printf '\nGestionnaire de fenetres :\n'
            printf '  1) gnome\n'
            printf '  2) sway\n'
            printf '  3) aucun / par defaut\n'
            printf 'Choix [3] : '
            local reply=""
            read -r reply || reply=""
            case "$reply" in
                1|gnome) wm_choice="gnome" ;;
                2|sway) wm_choice="sway" ;;
                ""|3|none|aucun) wm_choice="none" ;;
                *)
                    warn "Choix inconnu ($reply); aucun gestionnaire supplementaire installe."
                    wm_choice="none"
                    ;;
            esac
        fi
    fi

    case "$wm_choice" in
        gnome)
            log "Configuring GNOME..."
            "$SCRIPT_DIR/gnome.sh"
            ;;
        sway)
            log "Configuring Sway..."
            "$SCRIPT_DIR/sway.sh"
            ;;
        none)
            log "No window manager selected."
            ;;
    esac
}

handle_reboot() {
    if [[ "$no_reboot" == true || "$assume_yes" == true ]]; then
        log "Installation complete. Reboot your machine to apply all changes."
        return 0
    fi

    printf 'Installation terminee. Redemarrer maintenant ? [o/N] : '
    local reply=""
    read -r reply || reply=""
    case "$reply" in
        o|O|y|Y)
            log "Rebooting..."
            reboot
            ;;
        *)
            log "Reboot skipped. Reboot later to apply all changes."
            ;;
    esac
}

main() {
    parse_args "$@"

    log "Updating system packages..."
    sudo dnf update -y

    install_rpmfusion

    log "Installing base DNF packages..."
    local -a base_packages=()
    mapfile -t base_packages < <(read_package_list "$SCRIPT_DIR/packages.txt")
    install_dnf_packages "${base_packages[@]}"

    install_flatpaks
    install_nerd_font
    configure_zsh
    sync_core_dotfiles
    run_antigravity_setup
    select_and_configure_wm
    install_theme_switcher
    handle_reboot
}

main "$@"
