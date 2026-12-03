#!/bin/sh
# Connected AirPods show in the I/O Registry as Apple (vendor 1452) HID
# devices with a Bluetooth address. The registry read costs about a tenth of
# the full run, so skip that run while nothing from Apple is connected.
# Fail open: if ioreg fails, run the full check.
if out=$(/usr/sbin/ioreg -r -k BT_ADDR -d1 2>/dev/null) \
   && ! printf '%s' "$out" | grep -q '"VendorID" = 1452$'; then
  printf '{"text":"","hidden":true}\n'
  exit 0
fi
exec "$(dirname "$0")/airpods.py"
