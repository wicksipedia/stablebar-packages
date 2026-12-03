# AirPods

Shows the battery of your AirPods Pro or AirPods Max in the bar, and switches noise control from
the popup. The widget appears when they connect and hides when they disconnect.

- **Bar:** the model's icon and the lowest earbud or headphone battery. It turns red at 20 % or
  below. The case does not count.
- **Popup:** the device name and model, a bar for each battery (Left, Right and Case, or the one
  battery of AirPods Max), and **Plugged into this Mac** while they charge from this Mac's USB.
- **Noise Control:** Off, Transparency, Adaptive and Noise Cancellation, as your model supports
  them. A tick marks the current mode, and a click switches it.
- **Sound Settings…** opens the Sound pane of System Settings.

The package finds the model from the Bluetooth product ID, so it still works after you rename your
AirPods. It reads the battery from `system_profiler`, and from IOBluetooth for the AirPods Max
battery that `system_profiler` leaves out. It checks every 5 seconds and when the Mac wakes, so a
change can take that long to show.

## Noise control needs airpods-control

macOS has no public way to set the listening mode. The package uses
[`airpods-control`](https://github.com/raulgg/airpods-control) for it, from your `PATH`,
`~/.local/bin`, `/opt/homebrew/bin` or `/usr/local/bin`. Without it, the popup shows the battery
only. `airpods-control` works over Bluetooth, so it reports no device while a USB cable carries
the audio.

It ships as source. To build version 0.4.0 into `~/.local`:

```sh
curl -fsSL https://github.com/raulgg/airpods-control/archive/refs/tags/v0.4.0.tar.gz | tar -xz -C /tmp
make -C /tmp/airpods-control-0.4.0 install PREFIX="$HOME/.local/lib/airpods-control"
ln -sf "$HOME/.local/lib/airpods-control/libexec/airpods-control/airpods-control" "$HOME/.local/bin/airpods-control"
```

## Permissions

StableBar needs Bluetooth access to read the AirPods Max battery. Allow it in **System Settings →
Privacy & Security → Bluetooth**.
