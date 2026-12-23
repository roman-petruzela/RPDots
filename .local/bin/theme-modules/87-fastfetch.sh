#!/usr/bin/env bash
set -euo pipefail

CFG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/fastfetch"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/fastfetch"
CFG_FILE="$CFG_DIR/config.jsonc"
LOGO_SVG="$CFG_DIR/logo.svg"
LOGO_OUT="$CACHE_DIR/logo.png"
mkdir -p "$CACHE_DIR"

accent=$(sed -n 's/^var primary *= *"#\([0-9a-fA-F]\{6\}\)".*/\1/p' \
    "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/Colors.js" 2>/dev/null || true)
accent="${accent:-e6e1e5}"

if command -v rsvg-convert >/dev/null 2>&1 && [[ -f "$LOGO_SVG" ]]; then
    sed "s/#000\"/#$accent\"/g" "$LOGO_SVG" | rsvg-convert -w 512 -h 512 -o "$LOGO_OUT" || true
fi

rgb="38;2;$((16#${accent:0:2}));$((16#${accent:2:2}));$((16#${accent:4:2}))"

cat >"$CFG_FILE" <<'EOF'
{
  "$schema": "https://github.com/fastfetch-cli/fastfetch/raw/dev/doc/json_schema.json",
  "logo": {
    "source": "~/.cache/fastfetch/logo.png",
    "type": "kitty-icat",
    "width": 22,
    "height": 11,
    "padding": { "top": 2, "left": 2, "right": 4 }
  },
  "display": {
    "separator": "  ",
    "key": { "width": 14 },
    "color": { "keys": "__ACCENT__", "title": "__ACCENT__" }
  },
  "modules": [
    "break",
    { "type": "title", "format": "{user-name-colored}@{host-name-colored}" },
    { "type": "separator", "string": "─", "times": 40 },
    { "type": "os", "key": "󰣇  OS", "format": "{pretty-name}" },
    { "type": "kernel", "key": "\uf17c  Kernel", "format": "{release}" },
    { "type": "wm", "key": "󱗃  WM", "format": "{pretty-name} {version}" },
    { "type": "terminal", "key": "\uf120  Terminal", "format": "{pretty-name}" },
    { "type": "packages", "key": "󰏗  Packages" },
    { "type": "uptime", "key": "󱫐  Uptime" },
    "break",
    { "type": "cpu", "key": "\uf2db  CPU", "format": "{name}" },
    { "type": "gpu", "key": "󰢮  GPU", "format": "{name}" },
    { "type": "memory", "key": "\uf1c0  Memory" },
    { "type": "disk", "key": "󰋊  Disk", "folders": "/" },
    { "type": "display", "key": "󰍹  Display", "format": "{width}x{height} @ {refresh-rate} Hz" },
    "break",
    { "type": "colors", "symbol": "circle" }
  ]
}
EOF

sed -i "s/__ACCENT__/$rgb/g" "$CFG_FILE"
chmod 0644 "$CFG_FILE"
