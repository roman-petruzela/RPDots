#!/usr/bin/env bash
set -euo pipefail
SRC="$(cd "$(dirname "$0")" && pwd)"

install -Dm755 "$SRC/rp-nvidia-flatpak-sync" /usr/local/bin/rp-nvidia-flatpak-sync
install -Dm644 "$SRC/rp-nvidia-flatpak.hook" /etc/pacman.d/hooks/rp-nvidia-flatpak.hook
/usr/local/bin/rp-nvidia-flatpak-sync
