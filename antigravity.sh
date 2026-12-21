#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

SKIP_APPS=false
NO_TIMER=false
ONLY_TARGET="all"

usage() {
    cat <<'EOF'
Usage: ./antigravity.sh [options]

Install and configure Antigravity (App, IDE, CLI), its systemd auto-updater,
global skills, and plugins (including pstack) without touching config.json.

Options:
  --skip-apps              Deploy updater, timer, skills, and plugins only.
  --only <app|ide|cli|all> Target passed to update-antigravity (default: all).
  --no-timer               Copy systemd unit files without enabling the timer.
  -h, --help               Show this help message.
EOF
}

validate_only_target() {
    case "$1" in
        app|ide|cli|all) ;;
        *) die "Invalid --only target: $1 (expected: app, ide, cli, or all)" ;;
    esac
}

while (($# > 0)); do
    case "$1" in
        --skip-apps)
            SKIP_APPS=true
            shift
            ;;
        --no-timer)
            NO_TIMER=true
            shift
            ;;
        --only)
            (($# >= 2)) || die "--only requires a value (app, ide, cli, or all)"
            validate_only_target "$2"
            ONLY_TARGET="$2"
            shift 2
            ;;
        --only=*)
            ONLY_TARGET="${1#*=}"
            validate_only_target "$ONLY_TARGET"
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            die "Unknown option: $1"
            ;;
    esac
done

log "Installing update-antigravity to $HOME/.local/bin/update-antigravity"
sync_file "$SCRIPT_DIR/antigravity/update-antigravity" "$HOME/.local/bin/update-antigravity"
chmod +x "$HOME/.local/bin/update-antigravity"

log "Installing systemd user units for antigravity-updater"
sync_file \
    "$SCRIPT_DIR/antigravity/systemd/antigravity-updater.service" \
    "$HOME/.config/systemd/user/antigravity-updater.service"
sync_file \
    "$SCRIPT_DIR/antigravity/systemd/antigravity-updater.timer" \
    "$HOME/.config/systemd/user/antigravity-updater.timer"

if [[ "$NO_TIMER" == false ]]; then
    if command -v systemctl >/dev/null 2>&1 && systemctl --user show-environment >/dev/null 2>&1; then
        systemctl --user daemon-reload
        systemctl --user enable --now antigravity-updater.timer
        log "Enabled antigravity-updater.timer"
    else
        warn "systemd user session unavailable; skipped enabling antigravity-updater.timer"
    fi
fi

if [[ -d "$SCRIPT_DIR/antigravity/skills" ]]; then
    for skill_dir in "$SCRIPT_DIR/antigravity/skills"/*; do
        [[ -d "$skill_dir" ]] || continue
        skill_name="$(basename "$skill_dir")"
        log "Deploying global skill: $skill_name"
        sync_dir "$skill_dir" "$HOME/.gemini/config/skills/$skill_name"
    done
fi

if [[ -d "$SCRIPT_DIR/antigravity/plugins" ]]; then
    for plugin_dir in "$SCRIPT_DIR/antigravity/plugins"/*; do
        [[ -d "$plugin_dir" ]] || continue
        plugin_name="$(basename "$plugin_dir")"
        log "Deploying plugin: $plugin_name"
        sync_dir "$plugin_dir" "$HOME/.gemini/config/plugins/$plugin_name"
    done
fi

if [[ "$SKIP_APPS" == false ]]; then
    log "Installing/updating Antigravity targets (--only $ONLY_TARGET)"
    "$HOME/.local/bin/update-antigravity" --install --only "$ONLY_TARGET"
fi
