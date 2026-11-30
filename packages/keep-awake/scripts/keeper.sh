#!/bin/sh
# keeper.sh <end epoch, 0 for no end> <allow|prevent display sleep> <lid on|off> <cutoff %> <jiggle on|off> <dim on|off>
# Holds the Mac awake until the end time, the battery cutoff, or a stop.
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

end=$1 display=$2 lid=$3 cutoff=$4 jiggle=$5 dimming=$6
# The lid is read every tick, the battery every BATTERY_S.
CHECK_S=${KEEP_AWAKE_CHECK_S:-2}
BATTERY_S=20
last_battery=0
JIGGLE_S=60
last_jiggle=0

printf '%s\n' "$$" > "$PID_FILE"
printf '%s %s %s %s %s %s\n' "$end" "$display" "$lid" "$cutoff" "$jiggle" "$dimming" > "$SESSION_FILE"

flags=-is
[ "$display" = prevent ] && flags=-dis
# -w ends the assertion when this shell dies, also by SIGKILL.
/usr/bin/caffeinate "$flags" -w "$$" &
caffeinate_pid=$!

finish() {
  kill "$caffeinate_pid" 2>/dev/null
  release_lid
  undim
  rm -f "$PID_FILE" "$SESSION_FILE"
  exit 0
}
trap finish EXIT INT TERM HUP

if [ "$lid" = on ] && ! lid_sleep_disabled; then
  if sudo -n "$PMSET" -a disablesleep 1 >/dev/null 2>&1; then
    : > "$LID_MARKER"
  else
    printf 'Lid closed needs the sudoers rule for pmset disablesleep\n' > "$REASON_FILE"
  fi
fi

while :; do
  if [ "$end" -gt 0 ] && [ "$(date +%s)" -ge "$end" ]; then
    exit 0
  fi
  now=$(date +%s)
  if [ $((now - last_battery)) -ge "$BATTERY_S" ]; then
    last_battery=$now
    if below_cutoff "$cutoff"; then
      printf 'Stopped at %s%% battery\n' "$cutoff" > "$REASON_FILE"
      exit 0
    fi
  fi
  if [ "$dimming" = on ] && lid_closed; then
    dim
  else
    undim
  fi
  if [ "$jiggle" = on ]; then
    if [ $((now - last_jiggle)) -ge "$JIGGLE_S" ] && [ "$(idle_seconds)" -ge 30 ]; then
      osascript -l JavaScript "$(dirname "$0")/jiggle.js" >/dev/null 2>&1
      last_jiggle=$now
    fi
  fi
  sleep "$CHECK_S" &
  wait $!
done
