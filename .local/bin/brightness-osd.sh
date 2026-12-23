#!/usr/bin/env bash
set -uo pipefail
action="${1:-up}"

case "$action" in
    up)   "$HOME/.local/bin/rp-brightness" up ;;
    down) "$HOME/.local/bin/rp-brightness" down ;;
esac

"$HOME/.local/bin/rp-shell" osd-brightness trigger || true
