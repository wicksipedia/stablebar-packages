#!/bin/sh
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

reap
read_options
duration=$("$(dirname "$0")/duration.sh")
reason=""
[ -f "$REASON_FILE" ] && reason=$(cat "$REASON_FILE")

# A changed setting applies to the running session at once.
if keeper_pid >/dev/null && read -r _ s_display s_lid s_cutoff s_jiggle s_dim < "$SESSION_FILE" \
  && [ "$s_display $s_lid $s_cutoff $s_jiggle $s_dim" != "$DISPLAY_SLEEP $LID $CUTOFF $JIGGLE $DIM_CLOSED" ]; then
  "$(dirname "$0")/control.sh" restart
  sleep 0.3
fi

icon=cup.and.saucer
if keeper_pid >/dev/null && read -r end _ < "$SESSION_FILE"; then
  icon=cup.and.saucer.fill
  if [ "$end" -gt 0 ]; then
    minutes=$(( (end - $(date +%s) + 59) / 60 ))
    [ "$minutes" -gt 0 ] || minutes=1
    text="${minutes}m"
    status="$minutes min remaining"
    if [ "$minutes" -ge 60 ]; then
      left="$((minutes / 60))h $((minutes % 60))m left"
    else
      left="$minutes min left"
    fi
  else
    text=Awake
    status="Keeping awake indefinitely"
    left="Awake until you stop it"
  fi
  if [ -f "$LID_MARKER" ]; then
    status="$status, also with the lid closed"
  elif [ "$LID" = on ] && lid_sleep_disabled; then
    status="$status. Another app keeps lid sleep off"
  fi
  [ "$CUTOFF" -gt 0 ] && status="$status. Stops at $CUTOFF% battery"
  [ -n "$reason" ] && status="$status. $reason"
else
  text=Off
  status=${reason:-No active session}
  left=${reason:-Off}
fi

if [ "$duration" = 0 ]; then
  durationLabel="∞"; timedLabel="Keep awake indefinitely"; timedIcon=infinity
else
  durationLabel="${duration}m"; timedLabel="Keep awake for $duration min"; timedIcon=timer
fi

[ "$LID" = on ] && lid=true || lid=false
[ "$BAR_DISPLAY" = icon ] && text=""
action=""
if [ "$CLICK_ACTION" = toggle ]; then
  action=",\"onClick\":\"\\\"\$PACKAGE_DIR/scripts/control.sh\\\" toggle\""
fi
printf '{"text":"%s","icon":"%s","values":{"duration":%s},"fields":{"duration":"%s","left":"%s","status":"%s","timedLabel":"%s","timedIcon":"%s","durationLabel":"%s","lid":"%s","cutoff":"%s"}%s}\n' \
  "$text" "$icon" "$duration" "$duration" "$left" "$status" "$timedLabel" "$timedIcon" "$durationLabel" "$lid" "$CUTOFF" "$action"
