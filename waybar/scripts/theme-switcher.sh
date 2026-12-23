#!/usr/bin/env bash
set -euo pipefail

THEME_SWITCH="$(command -v theme-switch 2>/dev/null || printf '%s' "$HOME/.local/bin/theme-switch")"

case "${1:-next}" in
    next)
        exec "$THEME_SWITCH" --toggle
        ;;
    list)
        exec "$THEME_SWITCH" --wofi
        ;;
    restore)
        exec "$THEME_SWITCH" "$("$THEME_SWITCH" --current)"
        ;;
    *)
        exec "$THEME_SWITCH" "$1"
        ;;
esac
