#!/usr/bin/env bash
set -euo pipefail

bars="${1:-12}"
cfg="$(mktemp)"
sed "s/^bars *=.*/bars = $bars/" "$HOME/.config/cava/config" >"$cfg"

cleanup() {
  rm -f "$cfg"
  [[ -n "${cava_pid:-}" ]] && kill "$cava_pid" 2>/dev/null || true
}
trap cleanup EXIT
trap exit INT TERM

cava -p "$cfg" > >(sed -u 's/;//g; s/0/▁/g; s/1/▂/g; s/2/▃/g; s/3/▄/g; s/4/▅/g; s/5/▆/g; s/6/▇/g; s/7/█/g;') &
cava_pid=$!
wait "$cava_pid"
