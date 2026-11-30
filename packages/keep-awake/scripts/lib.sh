#!/bin/sh
# shellcheck disable=SC2034 # The scripts that source this file use these names.
# Shared by the keep-awake scripts. Sourced, not run.

# The keeper's pid and the lid marker stay on this Mac. $CONFIG_DIR can sync
# through iCloud to another Mac.
STATE_DIR=${KEEP_AWAKE_STATE:-$HOME/.local/state/stablebar-keep-awake}
PID_FILE=$STATE_DIR/keeper.pid
SESSION_FILE=$STATE_DIR/session
LID_MARKER=$STATE_DIR/lid
REASON_FILE=$STATE_DIR/reason
BRIGHTNESS_FILE=$STATE_DIR/brightness
PMSET=/usr/bin/pmset

mkdir -p "$STATE_DIR"

# Prints "<percent> battery", "<percent> ac" or "none".
battery() {
  if [ -n "$KEEP_AWAKE_BATTERY" ]; then
    printf '%s\n' "$KEEP_AWAKE_BATTERY"
    return
  fi
  "$PMSET" -g batt | awk '
    /drawing from/ { source = ($0 ~ /Battery Power/) ? "battery" : "ac" }
    /InternalBattery/ { match($0, /[0-9]+%/); percent = substr($0, RSTART, RLENGTH - 1) }
    END { if (percent == "") print "none"; else print percent, source }'
}

# Exit status 0 when the battery is at or below the cutoff and discharging.
below_cutoff() {
  [ "${1:-0}" -gt 0 ] || return 1
  reading=$(battery)
  percent=${reading% *}
  [ "${reading#* }" = battery ] && [ "$percent" -le "$1" ]
}

# Reads the settings: LID (on or off) and CUTOFF (a percent, 0 for never).
read_options() {
  LID=on
  [ "$LID_CLOSED" = sleep ] && LID=off
  CUTOFF=${BATTERY_CUTOFF%\%}
  case $CUTOFF in ""|*[!0-9]*) CUTOFF=0 ;; esac
}

# Seconds since the last keyboard, mouse or trackpad event.
idle_seconds() {
  ioreg -c IOHIDSystem | awk '/HIDIdleTime/ { print int($NF / 1000000000); exit }'
}

keeper_pid() {
  [ -f "$PID_FILE" ] || return 1
  pid=$(cat "$PID_FILE")
  # A pid can be reused, so check that it is still the keeper.
  ps -p "$pid" -o command= 2>/dev/null | grep -q 'keep-awake.*keeper.sh' || return 1
  printf '%s\n' "$pid"
}

lid_sleep_disabled() {
  "$PMSET" -g | awk '/SleepDisabled/ { print $2 }' | grep -qx 1
}

# Turns lid sleep back on, but only when this package turned it off.
release_lid() {
  [ -f "$LID_MARKER" ] || return 0
  sudo -n "$PMSET" -a disablesleep 0 >/dev/null 2>&1 && rm -f "$LID_MARKER"
}

lid_closed() {
  ioreg -r -k AppleClamshellState -d 4 | grep -q '"AppleClamshellState" = Yes'
}

brightness() {
  osascript -l JavaScript "$(dirname "$0")/brightness.js" "$@" 2>/dev/null
}

# Saves the brightness of the built-in display and sets it to 0.
dim() {
  [ -f "$BRIGHTNESS_FILE" ] && return 0
  level=$(brightness get)
  [ -n "$level" ] || return 0
  printf '%s\n' "$level" > "$BRIGHTNESS_FILE"
  brightness set 0 >/dev/null
}

undim() {
  [ -f "$BRIGHTNESS_FILE" ] || return 0
  brightness set "$(cat "$BRIGHTNESS_FILE")" >/dev/null
  rm -f "$BRIGHTNESS_FILE"
}

# A keeper that was killed, or a logout, leaves the files behind. Clean them,
# so that lid sleep does not stay off and the display dark with nothing holding them.
reap() {
  keeper_pid >/dev/null && return 0
  release_lid
  undim
  rm -f "$PID_FILE" "$SESSION_FILE"
}
