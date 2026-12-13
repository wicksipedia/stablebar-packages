#!/bin/sh
# control.sh <toggle|timed|stop|duration|restart>|timed|stop|duration>|timed|stop|duration|lid|cutoff>
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

reap
read_options
selected=$("$(dirname "$0")/duration.sh")
running=$(keeper_pid) || running=""

stop() {
  [ -n "$running" ] || return 0
  kill "$running" 2>/dev/null
  # Wait for its trap to turn lid sleep back on before a new keeper starts.
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    keeper_pid >/dev/null || return 0
    sleep 0.1
  done
}

# start <minutes, 0 for no end> [end epoch to keep]
start() {
  if below_cutoff "$CUTOFF"; then
    printf 'Battery is below %s%%\n' "$CUTOFF" > "$REASON_FILE"
    return 0
  fi
  rm -f "$REASON_FILE"
  end=${2:-0}
  if [ -z "$2" ] && [ "$1" -gt 0 ]; then
    end=$(( $(date +%s) + $1 * 60 ))
  fi
  # A session of its own, so that StableBar's end of this command ends nothing.
  nohup /usr/bin/perl -MPOSIX -e 'POSIX::setsid(); exec @ARGV or exit 127' \
    "$(dirname "$0")/keeper.sh" "$end" "$DISPLAY_SLEEP" "$LID" "$CUTOFF" "$JIGGLE" "$DIM_CLOSED" \
    </dev/null >/dev/null 2>&1 &
  # nohup and perl exec, so $! is also the keeper's pid.
  child=$!
  # The keeper writes its files after it starts. Wait for them, or the next
  # session.sh shows no session.
  tries=40
  while [ "$tries" -gt 0 ]; do
    if read -r pid 2>/dev/null < "$PID_FILE" && [ "$pid" = "$child" ] &&
      read -r session 2>/dev/null < "$SESSION_FILE" &&
      [ "$session" = "$end $DISPLAY_SLEEP $LID $CUTOFF $JIGGLE $DIM_CLOSED" ]; then
      return 0
    fi
    if ! kill -0 "$child" 2>/dev/null; then
      # The keeper exits 0 when it stops by itself at the end time or the battery cutoff.
      wait "$child" && return 0
      break
    fi
    tries=$((tries - 1))
    sleep 0.05
  done
  # A keeper without its pid file cannot be stopped later.
  [ "$tries" -gt 0 ] || kill "$child" 2>/dev/null
  [ -f "$REASON_FILE" ] || printf 'Keep awake did not start\n' > "$REASON_FILE"
  return 1
}

# Starts the session again with new options, at the same end time.
restart() {
  [ -n "$running" ] || return 0
  read -r end _ < "$SESSION_FILE" || end=0
  stop
  start 0 "$end"
}

case $1 in
  toggle) if [ -n "$running" ]; then stop; else start "$selected"; fi ;;
  timed) stop; start "$selected" ;;
  stop) stop; rm -f "$REASON_FILE" ;;
  restart) restart ;;
  duration)
    selected=$(printf '%.0f' "$VALUE")
    printf '%s %s\n' "$DURATION" "$selected" > "$CONFIG_DIR/keep-awake-duration"
    if [ -n "$running" ]; then stop; start "$selected"; fi
    ;;
esac
