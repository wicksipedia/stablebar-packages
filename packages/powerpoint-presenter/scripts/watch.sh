#!/bin/bash
set -u

emit() {
    if [[ -z $1 ]]; then
        printf '%s\n' '{"text":"","hidden":true}'
    else
        printf '{"text":"%s","hidden":false}\n' "$1"
    fi
}

if [[ -z ${STABLEBAR:-} || -z ${STABLEBAR_CONFIG:-} ]]; then
    emit "Presenter: no StableBar path"
    exit 1
fi

state=idle
shown=none
nap=

say() {
    [[ $1 == "$shown" ]] && return
    emit "$1" || exit 0
    shown=$1
}

bar() { "$STABLEBAR" --config "$STABLEBAR_CONFIG" "$1" >/dev/null 2>&1; }

restore() {
    [[ $state == hidden ]] || return 0
    bar --show && state=idle
}

finish() {
    [[ -n $nap ]] && kill "$nap" 2>/dev/null
    restore
}

pause() {
    sleep "$1" &
    nap=$!
    wait "$nap"
    nap=
}

probe() {
    /usr/bin/osascript 2>&1 <<'APPLESCRIPT'
if application "Microsoft PowerPoint" is not running then return false
with timeout of 5 seconds
    tell application "Microsoft PowerPoint"
        repeat with slideWindow in (get every slide show window)
            if is full screen of slideWindow then return true
        end repeat
    end tell
end timeout
return false
APPLESCRIPT
}

trap finish EXIT
trap 'exit 0' INT TERM HUP PIPE

say ""
while true; do
    presenting=false
    if /usr/bin/pgrep -xq "Microsoft PowerPoint"; then
        if ! presenting=$(probe); then
            restore
            if [[ $presenting == *-1743* ]]; then
                say "PowerPoint: allow Automation"
                while /usr/bin/pgrep -xq "Microsoft PowerPoint"; do pause 5; done
                continue
            fi
            say "PowerPoint: no response"
            pause 5
            continue
        fi
    fi
    case $presenting in
        true)
            if [[ $state == idle ]]; then
                if bar --hide; then state=hidden; say ""; else say "Presenter: hide failed"; fi
            fi ;;
        false)
            if restore; then say ""; else say "Presenter: show failed"; fi ;;
        *)
            restore
            say "PowerPoint: bad reply" ;;
    esac
    pause 1
done
