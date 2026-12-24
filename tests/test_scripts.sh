#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TMP_ROOT"' EXIT

fail() {
    printf '[FAIL] %s\n' "$*" >&2
    exit 1
}

assert_file() {
    [[ -f "$1" ]] || fail "Expected file missing: $1"
}

assert_exec() {
    [[ -x "$1" ]] || fail "Expected executable missing: $1"
}

assert_log_contains() {
    local log_file="$1"
    local pattern="$2"
    grep -Fq -- "$pattern" "$log_file" || fail "Expected log '$log_file' to contain: $pattern"
}

assert_log_not_contains() {
    local log_file="$1"
    local pattern="$2"
    if grep -Fq -- "$pattern" "$log_file"; then
        fail "Expected log '$log_file' NOT to contain: $pattern"
    fi
}

create_stubs() {
    local bin_dir="$1"
    local log_file="$2"
    local rpm_state_dir="$3"
    mkdir -p "$bin_dir" "$rpm_state_dir"

    cat >"$bin_dir/sudo" <<'EOF'
#!/usr/bin/env bash
printf 'sudo %s\n' "$*" >>"$MOCK_LOG"
exec "$@"
EOF

    cat >"$bin_dir/dnf" <<'EOF'
#!/usr/bin/env bash
printf 'dnf %s\n' "$*" >>"$MOCK_LOG"
if [[ "${1:-}" == "info" && "${2:-}" == "SwayNotificationCenter" ]]; then
    exit 1
fi
if [[ "${1:-}" == "install" ]]; then
    for arg in "$@"; do
        case "$arg" in
            *rpmfusion-free-release*) touch "$MOCK_RPM_STATE/rpmfusion-free-release" ;;
            *rpmfusion-nonfree-release*) touch "$MOCK_RPM_STATE/rpmfusion-nonfree-release" ;;
        esac
    done
fi
exit 0
EOF

    cat >"$bin_dir/rpm" <<'EOF'
#!/usr/bin/env bash
printf 'rpm %s\n' "$*" >>"$MOCK_LOG"
if [[ "${1:-}" == "-E" && "${2:-}" == "%fedora" ]]; then
    echo "42"
    exit 0
fi
if [[ "${1:-}" == "-q" ]]; then
    [[ -f "$MOCK_RPM_STATE/${2:-}" ]]
    exit $?
fi
exit 0
EOF

    cat >"$bin_dir/flatpak" <<'EOF'
#!/usr/bin/env bash
printf 'flatpak %s\n' "$*" >>"$MOCK_LOG"
exit 0
EOF

    cat >"$bin_dir/curl" <<'EOF'
#!/usr/bin/env bash
printf 'curl %s\n' "$*" >>"$MOCK_LOG"
out=""
prev=""
for arg in "$@"; do
    if [[ "$prev" == "-o" ]]; then
        out="$arg"
    fi
    prev="$arg"
done
if [[ -n "$out" ]]; then
    printf 'fake-zip' >"$out"
else
    printf 'mkdir -p "$HOME/.oh-my-zsh"\n'
fi
exit 0
EOF

    cat >"$bin_dir/unzip" <<'EOF'
#!/usr/bin/env bash
printf 'unzip %s\n' "$*" >>"$MOCK_LOG"
dest=""
prev=""
for arg in "$@"; do
    if [[ "$prev" == "-d" ]]; then
        dest="$arg"
    fi
    prev="$arg"
done
if [[ -n "$dest" ]]; then
    mkdir -p "$dest"
    touch "$dest/JetBrainsMonoNerdFont-Regular.ttf"
fi
exit 0
EOF

    cat >"$bin_dir/fc-cache" <<'EOF'
#!/usr/bin/env bash
printf 'fc-cache %s\n' "$*" >>"$MOCK_LOG"
exit 0
EOF

    cat >"$bin_dir/zsh" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF

    cat >"$bin_dir/chsh" <<'EOF'
#!/usr/bin/env bash
printf 'chsh %s\n' "$*" >>"$MOCK_LOG"
exit 0
EOF

    cat >"$bin_dir/git" <<'EOF'
#!/usr/bin/env bash
printf 'git %s\n' "$*" >>"$MOCK_LOG"
if [[ "${1:-}" == "clone" ]]; then
    dest="${@: -1}"
    mkdir -p "$dest/.git"
    exit 0
fi
exit 0
EOF

    cat >"$bin_dir/gsettings" <<'EOF'
#!/usr/bin/env bash
printf 'gsettings %s\n' "$*" >>"$MOCK_LOG"
if [[ "${1:-}" == "list-schemas" ]]; then
    echo "org.gnome.shell.extensions.dash-to-dock"
fi
exit 0
EOF

    cat >"$bin_dir/gnome-extensions" <<'EOF'
#!/usr/bin/env bash
printf 'gnome-extensions %s\n' "$*" >>"$MOCK_LOG"
exit 0
EOF

    cat >"$bin_dir/systemctl" <<'EOF'
#!/usr/bin/env bash
printf 'systemctl %s\n' "$*" >>"$MOCK_LOG"
exit 0
EOF

    cat >"$bin_dir/gdbus" <<'EOF'
#!/usr/bin/env bash
printf 'gdbus %s\n' "$*" >>"$MOCK_LOG"
exit 1
EOF

    cat >"$bin_dir/reboot" <<'EOF'
#!/usr/bin/env bash
printf 'reboot %s\n' "$*" >>"$MOCK_LOG"
exit 1
EOF

    chmod +x "$bin_dir"/*
}

printf '[check] bash syntax check\n'
bash -n \
    "$REPO_DIR/lib/common.sh" \
    "$REPO_DIR/install.sh" \
    "$REPO_DIR/gnome.sh" \
    "$REPO_DIR/sway.sh" \
    "$REPO_DIR/antigravity.sh" \
    "$REPO_DIR/bin/theme-switch" \
    "$REPO_DIR/waybar/scripts/theme-switcher.sh" \
    "$REPO_DIR/tests/test_scripts.sh"

printf '[check] hardcoded /home/nexxo audit\n'
if grep -rn '/home/nexxo' "$REPO_DIR" \
    --exclude-dir=.git \
    --exclude-dir=antigravity \
    --exclude-dir=tests \
    --exclude='*.png' \
    --exclude='*.jpg'; then
    fail "Found hardcoded /home/nexxo reference in repo"
fi

printf '[check] install.sh --wm sway idempotency\n'
SWAY_HOME="$TMP_ROOT/home-sway"
SWAY_BIN="$TMP_ROOT/bin-sway"
SWAY_LOG1="$TMP_ROOT/sway-run1.log"
SWAY_LOG2="$TMP_ROOT/sway-run2.log"
SWAY_RPM="$TMP_ROOT/rpm-sway"
mkdir -p "$SWAY_HOME"
create_stubs "$SWAY_BIN" "$SWAY_LOG1" "$SWAY_RPM"

HOME="$SWAY_HOME" PATH="$SWAY_BIN:$PATH" SHELL="/bin/bash" MOCK_LOG="$SWAY_LOG1" MOCK_RPM_STATE="$SWAY_RPM" \
    "$REPO_DIR/install.sh" --wm sway --no-antigravity --no-reboot >/dev/null

assert_file "$SWAY_HOME/.zshrc"
assert_file "$SWAY_HOME/.config/kitty/kitty.conf"
assert_file "$SWAY_HOME/.config/fastfetch/config.jsonc"
assert_file "$SWAY_HOME/.config/nvim/init.lua"
assert_file "$SWAY_HOME/.config/yazi/theme.toml"
assert_file "$SWAY_HOME/.config/sway/config"
assert_file "$SWAY_HOME/.config/waybar/config"
assert_file "$SWAY_HOME/.config/wofi/style.css"
assert_file "$SWAY_HOME/.config/swaync/config.json"
assert_file "$SWAY_HOME/.config/swaylock/config"
assert_file "$SWAY_HOME/.config/wlogout/layout"
assert_exec "$SWAY_HOME/.config/waybar/scripts/uptime.sh"
assert_exec "$SWAY_HOME/.config/waybar/scripts/theme-switcher.sh"
assert_exec "$SWAY_HOME/.local/bin/theme-switch"
assert_exec "$SWAY_HOME/.local/bin/java-to-puml"
assert_file "$SWAY_HOME/.local/share/dotfiles-themes/gruvbox/theme.conf"
assert_file "$SWAY_HOME/.local/share/dotfiles-themes/vague/theme.conf"
assert_file "$SWAY_HOME/.local/share/fonts/JetBrainsMono/JetBrainsMonoNerdFont-Regular.ttf"
[[ -d "$SWAY_HOME/.oh-my-zsh" ]] || fail "Oh My Zsh not installed"
[[ -d "$SWAY_HOME/powerlevel10k/.git" ]] || fail "Powerlevel10k not installed"
assert_log_contains "$SWAY_LOG1" "flatpak remote-add --if-not-exists flathub"
assert_log_contains "$SWAY_LOG1" "flatpak install -y flathub app.zen_browser.zen com.spotify.Client md.obsidian.Obsidian com.mattjakeman.ExtensionManager"
assert_log_contains "$SWAY_LOG1" "dnf copr enable -y lihaohong/yazi"
assert_log_contains "$SWAY_LOG1" "dnf copr enable -y erikreider/SwayNotificationCenter"
assert_log_contains "$SWAY_LOG1" "dnf install -y SwayNotificationCenter"
assert_log_contains "$SWAY_LOG1" "systemctl enable --now bluetooth.service"
assert_log_contains "$SWAY_LOG1" "systemctl enable --now power-profiles-daemon.service"
assert_log_not_contains "$SWAY_LOG1" "reboot"

HOME="$SWAY_HOME" PATH="$SWAY_BIN:$PATH" SHELL="/bin/zsh" MOCK_LOG="$SWAY_LOG2" MOCK_RPM_STATE="$SWAY_RPM" \
    "$REPO_DIR/install.sh" --wm sway --no-antigravity --no-reboot >/dev/null

assert_log_not_contains "$SWAY_LOG2" "mirrors.rpmfusion.org"
assert_log_not_contains "$SWAY_LOG2" "JetBrainsMono.zip"
assert_log_not_contains "$SWAY_LOG2" "ohmyzsh"
assert_log_not_contains "$SWAY_LOG2" "git clone"
assert_log_contains "$SWAY_LOG2" "pull --ff-only"

printf '[check] gnome.sh\n'
GNOME_HOME="$TMP_ROOT/home-gnome"
GNOME_BIN="$TMP_ROOT/bin-gnome"
GNOME_LOG="$TMP_ROOT/gnome.log"
GNOME_RPM="$TMP_ROOT/rpm-gnome"
mkdir -p "$GNOME_HOME"
create_stubs "$GNOME_BIN" "$GNOME_LOG" "$GNOME_RPM"

HOME="$GNOME_HOME" PATH="$GNOME_BIN:$PATH" MOCK_LOG="$GNOME_LOG" MOCK_RPM_STATE="$GNOME_RPM" \
    "$REPO_DIR/gnome.sh" >/dev/null

assert_file "$GNOME_HOME/.local/share/backgrounds/wallpapergnome.jpg"
assert_log_contains "$GNOME_LOG" "dnf install -y gnome-tweaks gnome-shell-extension-dash-to-dock gnome-shell-extension-appindicator gnome-shell-extension-gpaste"
assert_log_contains "$GNOME_LOG" "gnome-extensions disable background-logo@fedorahosted.org"
assert_log_contains "$GNOME_LOG" "gnome-extensions enable dash-to-dock@micxgx.gmail.com"
assert_log_contains "$GNOME_LOG" "gsettings set org.gnome.shell.extensions.dash-to-dock dock-position"
assert_log_not_contains "$GNOME_LOG" "gdbus"

printf '[check] antigravity.sh skills, plugins, systemd timer, and config.json safety\n'
AGY_HOME="$TMP_ROOT/home-agy"
AGY_BIN="$TMP_ROOT/bin-agy"
AGY_LOG="$TMP_ROOT/agy.log"
AGY_RPM="$TMP_ROOT/rpm-agy"
mkdir -p "$AGY_HOME/.gemini/config/skills/custom-user-skill" "$AGY_HOME/.gemini/config/plugins/custom-user-plugin"
printf '{"userSettings":{"keep":true}}\n' >"$AGY_HOME/.gemini/config/config.json"
printf 'keep-skill\n' >"$AGY_HOME/.gemini/config/skills/custom-user-skill/SKILL.md"
printf '{"name":"custom"}\n' >"$AGY_HOME/.gemini/config/plugins/custom-user-plugin/plugin.json"
create_stubs "$AGY_BIN" "$AGY_LOG" "$AGY_RPM"

HOME="$AGY_HOME" PATH="$AGY_BIN:$PATH" MOCK_LOG="$AGY_LOG" MOCK_RPM_STATE="$AGY_RPM" \
    "$REPO_DIR/antigravity.sh" --skip-apps >/dev/null
HOME="$AGY_HOME" PATH="$AGY_BIN:$PATH" MOCK_LOG="$AGY_LOG" MOCK_RPM_STATE="$AGY_RPM" \
    "$REPO_DIR/antigravity.sh" --skip-apps >/dev/null

assert_exec "$AGY_HOME/.local/bin/update-antigravity"
assert_file "$AGY_HOME/.config/systemd/user/antigravity-updater.service"
assert_file "$AGY_HOME/.config/systemd/user/antigravity-updater.timer"
assert_log_contains "$AGY_LOG" "systemctl --user daemon-reload"
assert_log_contains "$AGY_LOG" "systemctl --user enable --now antigravity-updater.timer"
assert_file "$AGY_HOME/.gemini/config/skills/frontend-design/SKILL.md"
assert_file "$AGY_HOME/.gemini/config/skills/libresprite/SKILL.md"
assert_file "$AGY_HOME/.gemini/config/skills/swiss-editorial-slides/SKILL.md"
assert_file "$AGY_HOME/.gemini/config/plugins/pstack/plugin.json"
assert_file "$AGY_HOME/.gemini/config/plugins/pstack/rules/pstack-models.md"
assert_file "$AGY_HOME/.gemini/config/skills/custom-user-skill/SKILL.md"
assert_file "$AGY_HOME/.gemini/config/plugins/custom-user-plugin/plugin.json"
[[ "$(cat "$AGY_HOME/.gemini/config/config.json")" == '{"userSettings":{"keep":true}}' ]] || fail "config.json was modified"

printf '[check] theme-switch\n'
TS_LOG="$TMP_ROOT/theme-switch.log"
mkdir -p "$SWAY_HOME/.config/btop"
printf 'shown_boxes = "cpu mem net proc"\n' >"$SWAY_HOME/.config/btop/btop.conf"

theme_list="$(HOME="$SWAY_HOME" PATH="$SWAY_BIN:$PATH" "$SWAY_HOME/.local/bin/theme-switch" --list)"
[[ "$theme_list" == $'gruvbox\nvague' ]] || fail "Unexpected --list output: $theme_list"

mkdir -p "$SWAY_HOME/.cache/fastfetch/images$SWAY_HOME/.config/fastfetch/logo-vague.jpg/0*375"
printf 'stale' >"$SWAY_HOME/.cache/fastfetch/images$SWAY_HOME/.config/fastfetch/logo-vague.jpg/0*375/kittyc"

HOME="$SWAY_HOME" PATH="$SWAY_BIN:$PATH" MOCK_LOG="$TS_LOG" THEME_SWITCH_NO_RELOAD=1 \
    "$SWAY_HOME/.local/bin/theme-switch" vague

[[ "$(cat "$SWAY_HOME/.local/state/dotfiles-theme/current")" == "vague" ]] || fail "State file did not update to vague"
[[ "$(HOME="$SWAY_HOME" "$SWAY_HOME/.local/bin/theme-switch" --current)" == "vague" ]] || fail "--current did not report vague"
assert_log_contains "$SWAY_HOME/.config/kitty/colors.conf" "background #141415"
assert_file "$SWAY_HOME/.config/fastfetch/logo-vague.jpg"
cmp -s "$REPO_DIR/themes/vague/fastfetch.jpg" "$SWAY_HOME/.config/fastfetch/logo-vague.jpg" || fail "Expected vague fastfetch image"
assert_log_contains "$SWAY_HOME/.config/fastfetch/config.jsonc" '"source": "~/.config/fastfetch/logo-vague.jpg"'
[[ ! -e "$SWAY_HOME/.cache/fastfetch/images$SWAY_HOME/.config/fastfetch/logo-vague.jpg" ]] || fail "Expected stale fastfetch cache to be cleared"
assert_file "$SWAY_HOME/.config/btop/themes/vague.theme"
assert_log_contains "$SWAY_HOME/.config/btop/themes/vague.theme" 'theme[main_bg]="#141415"'
assert_log_contains "$SWAY_HOME/.config/btop/btop.conf" 'color_theme = "vague"'
assert_log_contains "$SWAY_HOME/.config/btop/btop.conf" 'shown_boxes = "cpu mem net proc"'
assert_file "$SWAY_HOME/.local/share/backgrounds/dotfiles-theme-vague.jpg"
assert_log_contains "$TS_LOG" "gsettings set org.gnome.desktop.interface accent-color 'slate'"
assert_log_contains "$TS_LOG" "gsettings set org.gnome.desktop.background picture-uri 'file://$SWAY_HOME/.local/share/backgrounds/dotfiles-theme-vague.jpg'"
assert_log_contains "$SWAY_HOME/.config/sway/theme.conf" "dotfiles-theme-vague.jpg"
assert_log_contains "$SWAY_HOME/.config/sway/theme.conf" "client.focused #6E94B2"
assert_log_contains "$SWAY_HOME/.config/waybar/colors.css" "@define-color background #141415;"
assert_log_contains "$SWAY_HOME/.config/wofi/colors.css" "@define-color bg #141415;"
assert_log_contains "$SWAY_HOME/.config/swaync/colors.css" "@define-color bg-primary #141415;"
assert_log_contains "$SWAY_HOME/.config/swaylock/config" "color=141415"
assert_log_contains "$SWAY_HOME/.config/wlogout/colors.css" "@define-color button-border #6E94B2;"
assert_log_contains "$SWAY_HOME/.config/yazi/theme.toml" 'cwd = { fg = "#9BB4BC" }'

btop_before="$(cat "$SWAY_HOME/.config/btop/btop.conf")"
kitty_before="$(cat "$SWAY_HOME/.config/kitty/colors.conf")"
sway_before="$(cat "$SWAY_HOME/.config/sway/theme.conf")"

HOME="$SWAY_HOME" PATH="$SWAY_BIN:$PATH" MOCK_LOG="$TS_LOG" THEME_SWITCH_NO_RELOAD=1 \
    "$SWAY_HOME/.local/bin/theme-switch" vague

[[ "$(cat "$SWAY_HOME/.config/btop/btop.conf")" == "$btop_before" ]] || fail "btop.conf changed on repeat vague apply"
[[ "$(cat "$SWAY_HOME/.config/kitty/colors.conf")" == "$kitty_before" ]] || fail "kitty/colors.conf changed on repeat vague apply"
[[ "$(cat "$SWAY_HOME/.config/sway/theme.conf")" == "$sway_before" ]] || fail "sway/theme.conf changed on repeat vague apply"
btop_theme_lines="$(grep -c '^[[:space:]]*color_theme[[:space:]]*=' "$SWAY_HOME/.config/btop/btop.conf")"
[[ "$btop_theme_lines" == "1" ]] || fail "Expected 1 color_theme line in btop.conf, got $btop_theme_lines"

TS_TOGGLE_LOG="$TMP_ROOT/theme-switch-toggle.log"
HOME="$SWAY_HOME" PATH="$SWAY_BIN:$PATH" MOCK_LOG="$TS_TOGGLE_LOG" THEME_SWITCH_NO_RELOAD=1 \
    "$SWAY_HOME/.local/bin/theme-switch" --toggle

[[ "$(HOME="$SWAY_HOME" "$SWAY_HOME/.local/bin/theme-switch" --current)" == "gruvbox" ]] || fail "--toggle did not cycle back to gruvbox"
assert_log_contains "$SWAY_HOME/.config/kitty/colors.conf" "background #2C2A24"
cmp -s "$REPO_DIR/themes/gruvbox/fastfetch.jpg" "$SWAY_HOME/.config/fastfetch/logo-gruvbox.jpg" || fail "Expected gruvbox fastfetch image after toggle"
assert_log_contains "$SWAY_HOME/.config/fastfetch/config.jsonc" '"source": "~/.config/fastfetch/logo-gruvbox.jpg"'
assert_log_contains "$TS_TOGGLE_LOG" "gsettings set org.gnome.desktop.interface accent-color 'yellow'"
assert_log_contains "$SWAY_HOME/.config/btop/btop.conf" 'color_theme = "gruvbox"'
btop_theme_lines="$(grep -c '^[[:space:]]*color_theme[[:space:]]*=' "$SWAY_HOME/.config/btop/btop.conf")"
[[ "$btop_theme_lines" == "1" ]] || fail "Expected 1 color_theme line in btop.conf after toggle, got $btop_theme_lines"

GNOME_ONLY_HOME="$TMP_ROOT/home-gnome-only"
GNOME_ONLY_LOG="$TMP_ROOT/theme-switch-gnome-only.log"
mkdir -p "$GNOME_ONLY_HOME/.config/kitty" "$GNOME_ONLY_HOME/.config/btop"

HOME="$GNOME_ONLY_HOME" PATH="$SWAY_BIN:$PATH" MOCK_LOG="$GNOME_ONLY_LOG" THEME_SWITCH_NO_RELOAD=1 \
    "$REPO_DIR/bin/theme-switch" vague

[[ ! -d "$GNOME_ONLY_HOME/.config/sway" ]] || fail "theme-switch created ~/.config/sway in GNOME-only HOME"
[[ ! -d "$GNOME_ONLY_HOME/.config/waybar" ]] || fail "theme-switch created ~/.config/waybar in GNOME-only HOME"
[[ ! -d "$GNOME_ONLY_HOME/.config/wofi" ]] || fail "theme-switch created ~/.config/wofi in GNOME-only HOME"
[[ ! -d "$GNOME_ONLY_HOME/.config/swaync" ]] || fail "theme-switch created ~/.config/swaync in GNOME-only HOME"
[[ ! -d "$GNOME_ONLY_HOME/.config/swaylock" ]] || fail "theme-switch created ~/.config/swaylock in GNOME-only HOME"
[[ ! -d "$GNOME_ONLY_HOME/.config/wlogout" ]] || fail "theme-switch created ~/.config/wlogout in GNOME-only HOME"
[[ ! -d "$GNOME_ONLY_HOME/.config/yazi" ]] || fail "theme-switch created ~/.config/yazi in GNOME-only HOME"
[[ "$(cat "$GNOME_ONLY_HOME/.local/state/dotfiles-theme/current")" == "vague" ]] || fail "GNOME-only state file not updated"
assert_log_contains "$GNOME_ONLY_HOME/.config/kitty/colors.conf" "background #141415"
assert_file "$GNOME_ONLY_HOME/.config/btop/themes/vague.theme"
assert_log_contains "$GNOME_ONLY_HOME/.config/btop/btop.conf" 'color_theme = "vague"'
assert_log_contains "$GNOME_ONLY_LOG" "gsettings set org.gnome.desktop.interface accent-color 'slate'"
assert_log_contains "$GNOME_ONLY_LOG" "gsettings set org.gnome.desktop.background picture-uri 'file://$GNOME_ONLY_HOME/.local/share/backgrounds/dotfiles-theme-vague.jpg'"

printf '[PASS] All shell script checks passed.\n'
