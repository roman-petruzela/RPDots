#!/usr/bin/env bash
set -euo pipefail
RP_AUDIO=rp-audio
STEP=2

case "${1:-up}" in
    mute) exec "$RP_AUDIO" mute toggle ;;
    up)   delta=$STEP ;;
    down) delta=-$STEP ;;
    *)    exec "$RP_AUDIO" volume "$@" ;;
esac

# Steps arriving while rp-audio is busy are summed and applied at once: parallel
# runs lose steps, serial ones lag behind the wheel.
dir=${XDG_RUNTIME_DIR:-/tmp}
pending=$dir/rp-volume.pending
exec 8>"$pending.lock" 9>"$dir/rp-volume.lock"
flock 8; echo "$delta" >>"$pending"; flock -u 8
flock 9

flock 8
sum=0
if [[ -f $pending ]]; then
    while read -r d; do sum=$((sum + d)); done <"$pending"
    rm "$pending"
fi
flock -u 8
((sum)) || exit 0

cur=$(pactl get-sink-volume @DEFAULT_SINK@ | awk 'NR==1{print $5+0}')
new=$((cur + sum))
((new < 0)) && new=0
((new > 100)) && new=100
"$RP_AUDIO" volume set "$new" 8>&- 9>&-
