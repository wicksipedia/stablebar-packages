# Keep awake

Keeps the Mac awake from the bar, with no other app: Off, Awake, or the minutes left. Click the
widget to start the chosen session, or to end the running one. Hover to see the time left and pick the duration:
15 minutes, 30 minutes, 1, 2 or 4 hours, or ∞.

Two settings handle the lid and the battery. A change applies to a running session within
five seconds.

- **With the lid closed: stay awake** (default) runs `sudo -n pmset -a disablesleep 1` for the session and
  `disablesleep 0` after it. It needs a sudoers rule that allows those two commands with no
  password (see below). If lid sleep was already off, the package leaves it as it was.
- **Dim the display with the lid closed** (default on). With lid sleep off, the display stays on
  behind the lid. The package sets its brightness to 0 within two seconds of the lid closing, and
  brings it back when the lid opens or the session ends.
- **Turn off on battery at** (default 20%) ends the session when the battery discharges to 10, 20, 30 or 50 %. It does
  nothing while the Mac charges, or on a Mac with no battery. Below the cutoff, a session does
  not start.

While a session runs, the screen stays unlocked: after 30 seconds with no input, the package moves
the mouse in place once a minute. The pointer does not move, and the screen saver, the idle lock
and away status in chat apps do not start. It needs StableBar to have Accessibility access. Turn
it off in the settings to let the screen lock while the Mac stays awake.

A background process holds the session, with `caffeinate`, so it runs on while the popup is
closed and checks the battery every 20 seconds. If that process is killed, the next refresh of
the widget turns lid sleep back on.

## Lid closed: the sudoers rule

`pmset -a disablesleep` needs root. Allow only its two forms, for your user:

```sh
printf '%s ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1\n' "$(id -un)" > /tmp/keep-awake
sudo visudo -cf /tmp/keep-awake && sudo install -m 0440 -o root -g wheel /tmp/keep-awake /etc/sudoers.d/keep-awake
```

Without it, the popup says so and the session runs with lid sleep on.

## Settings

- **Default session:** 15, 30, 60, 120 or 240 minutes, or indefinitely (default: 60).
- **Display sleep during sessions:** allow (default) or prevent.
- **Keep the screen unlocked:** on (default) or off.
- **With the lid closed:** stay awake (default) or sleep.
- **Dim the display with the lid closed:** on (default) or off.
- **Turn off on battery at:** never, 10%, 20% (default), 30% or 50%.
- **Bar display:** status text (default) or icon only.
- **Click the bar widget to:** toggle the session (default) or open the controls.

The duration you pick is saved in `keep-awake-duration` beside your configuration. The session's process ID and the lid marker are
in `~/.local/state/stablebar-keep-awake`, on this Mac only.

Closing the lid turns the display off. If macOS asks for the password right after the display
turns off (**Lock Screen** in System Settings), you sign in again when you open the lid, also while
the Mac stays awake.
