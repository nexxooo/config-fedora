# Gruvbox dotfiles for Fedora

Fedora dotfiles for Sway and GNOME using a Gruvbox palette.

![Sway desktop preview](asset/image.png)

![GNOME desktop preview](asset/gnome.png)

## Full install

Run `install.sh` from the repository root to update Fedora, enable RPM Fusion, install base packages and Flatpaks, configure Zsh with Oh My Zsh and Powerlevel10k, sync core dotfiles, install Antigravity, and configure either Sway or GNOME.

```bash
./install.sh
```

Pass flags to run unattended or skip optional components:

```bash
./install.sh --wm sway --no-reboot
./install.sh --wm gnome --no-antigravity --yes
```

Available flags:

- `--wm <gnome|sway|none>` selects the window manager without prompting.
- `--no-antigravity` skips Antigravity installation and config sync.
- `--no-reboot` prints a reminder instead of asking to reboot.
- `--yes` skips interactive prompts and skips rebooting.
- `-h`, `--help` prints usage details.

## Standalone scripts

Run each script on its own when you only need one part of the setup:

- `./sway.sh` installs Sway packages, enables the `yazi` and `SwayNotificationCenter` COPR repositories as needed, copies Sway, Waybar, Wofi, SwayNC, Swaylock, Wlogout, and Yazi configs into `~/.config/`, marks Waybar scripts executable, and enables Bluetooth and power-profiles services.
- `./gnome.sh` installs `gnome-tweaks` and GNOME Shell extensions, copies the Gruvbox wallpaper to `~/.local/share/backgrounds/`, applies theme, input, Nautilus, and `dash-to-dock` settings, and toggles extensions.
- `./antigravity.sh` installs `update-antigravity` into `~/.local/bin/`, installs and enables the `antigravity-updater.timer` user systemd timer, syncs global skills (`frontend-design`, `libresprite`, `swiss-editorial-slides`) and the `pstack` plugin into `~/.gemini/config/` without touching `config.json`, and installs Antigravity App, IDE, and CLI (`agy`).

## Antigravity updater and bundled skills

The Antigravity setup installs `update-antigravity` and a user systemd timer (`antigravity-updater.timer`) that checks for updates every 6 hours.

```bash
update-antigravity
update-antigravity --check
update-antigravity --install --only all
./antigravity.sh --skip-apps
```

`antigravity/` stores `pstack` (with its Antigravity harness adapter and model rules) and the global skills so every fresh machine gets the same Antigravity environment.

## Theme switcher

Switch between `gruvbox` and `vague` across Neovim, Kitty, btop, wallpaper, GNOME, and Sway (when installed) with `theme-switch` (installed into `~/.local/bin/` by `install.sh`):

```bash
theme-switch --list
theme-switch vague
theme-switch gruvbox
theme-switch --toggle
```

## Java UML generator

`install.sh` also installs `java-to-puml` into `~/.local/bin/`, used by Neovim (`<leader>ug`) or directly from the terminal to generate IUT `strictuml` PlantUML class diagrams from Java sources:

```bash
java-to-puml ./src -o diagram.puml
```

## Tests

Run the shell and Python test suites from the repository root (both run in isolated temporary `HOME` directories without touching the host system):

```bash
./tests/test_scripts.sh
python3 -m unittest discover -s tests -v
```

## Status

- [x] GNOME script (`gnome.sh`)
- [x] Sway script (`sway.sh`)
- [x] Antigravity script (`antigravity.sh`)
