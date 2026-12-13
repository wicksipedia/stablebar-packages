#!/bin/bash
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
export CONFIG_DIR="$scratch" KEEP_AWAKE_STATE="$scratch/state"
export DURATION=60 DISPLAY_SLEEP=allow LID_CLOSED=sleep BATTERY_CUTOFF=20%
export BAR_DISPLAY=icon CLICK_ACTION=toggle JIGGLE=off DIM_CLOSED=off
export KEEP_AWAKE_BATTERY="90 ac"

scripts="$scratch/keep-awake"
mkdir "$scripts"
cp "$root"/packages/keep-awake/scripts/{control,duration,lib,session}.sh "$scripts/"
cat > "$scripts/keeper.sh" <<'KEEPER'
#!/bin/sh
set -eu
sleep 0.15
echo "$$" > "$KEEP_AWAKE_STATE/keeper.pid"
sleep 0.1
echo "$*" > "$KEEP_AWAKE_STATE/session"
sleep 2 &
wait "$!"
KEEPER
chmod +x "$scripts/keeper.sh"

"$scripts/control.sh" toggle
icon=$("$scripts/session.sh" | jq -r .icon)
echo "First refresh returned $icon"
[[ "$icon" == cup.and.saucer.fill ]] || exit 1
"$scripts/control.sh" toggle
icon=$("$scripts/session.sh" | jq -r .icon)
echo "Second refresh returned $icon"
[[ "$icon" == cup.and.saucer ]] || exit 1
