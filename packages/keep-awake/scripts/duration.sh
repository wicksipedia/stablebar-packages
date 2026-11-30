#!/bin/sh

selected=$DURATION
if [ -f "$CONFIG_DIR/keep-awake-duration" ]; then
  read -r savedDefault selectedDuration < "$CONFIG_DIR/keep-awake-duration"
  [ "$savedDefault" != "$DURATION" ] || selected=$selectedDuration
fi
[ "$selected" = indefinitely ] && selected=0
printf '%s\n' "$selected"
