#!/usr/bin/env python3
"""AirPods Pro and AirPods Max battery and noise control, as StableBar script widget JSON.

Ported from omacchiato's omacchiato-airpods. system_profiler finds the
devices, IOBluetooth (through battery.js) fills in the battery that
system_profiler leaves out for AirPods Max, and airpods-control, when it is
installed, reads and sets the listening mode.
"""
import glob
import json
import os
import plistlib
import shlex
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
# The user can rename a device, so the model comes from its Bluetooth product ID.
# macOS ships the ID of each Apple model as a tag of a type in CoreTypes.
CORETYPES = "/System/Library/CoreServices/CoreTypes.bundle/Contents/Library/*/Contents/Info.plist"
PRODUCT_TAG = "public.bluetooth-vendor-product-id"
APPLE = 76
# CoreTypes lists 0x2014 and newer only
OLDER = {0x200A: ("com.apple.airpods-max", None), 0x200E: ("com.apple.airpods-pro", None)}
FAMILIES = [("com.apple.airpods-pro", "AirPods Pro", "airpods.pro"),
            ("com.apple.airpods-max", "AirPods Max", "airpods.max")]
MODES = {"off": ("Off", "speaker.wave.2"), "transparency": ("Transparency", "ear"),
         "adaptive": ("Adaptive", "sparkles"),
         "noise-cancellation": ("Noise Cancellation", "person.wave.2.fill")}
BATTERY_NAMES = {"Main": "Battery"}
BATTERY_ORDER = ["Left", "Right", "Battery", "Case"]
LOW = 20
TIMEOUT_S = 5
EXTRA_PATH = [os.path.expanduser("~/.local/bin"), "/opt/homebrew/bin", "/usr/local/bin"]


def run_json(args):
    try:
        r = subprocess.run(args, capture_output=True, text=True, timeout=TIMEOUT_S)
        return json.loads(r.stdout)
    except (OSError, subprocess.SubprocessError, ValueError):
        return None


def address(value):
    return str(value).lower().replace(":", "").replace("-", "")


def live_battery():
    """{address: {part: percent}} from IOBluetooth. AirPods Max report no
    battery to system_profiler."""
    found = {}
    for d in run_json(["/usr/bin/osascript", "-l", "JavaScript", os.path.join(HERE, "battery.js")]) or []:
        parts = {name: d.get(key) for name, key in
                 (("Battery", "single"), ("Left", "left"), ("Right", "right"), ("Case", "case"))}
        found[address(d.get("addr", ""))] = {k: v for k, v in parts.items() if isinstance(v, int) and v > 0}
    return found


def plugged():
    """The serial number of each AirPods on USB. Nothing reports whether
    AirPods charge, so a cable to this Mac is the closest fact."""
    try:
        r = subprocess.run(["/usr/sbin/ioreg", "-arc", "IOUSBHostDevice"],
                           capture_output=True, timeout=TIMEOUT_S)
        devices = plistlib.loads(r.stdout)
    except (OSError, subprocess.SubprocessError, ValueError):
        return set()
    return {str(d.get("kUSBSerialNumberString")) for d in devices
            if isinstance(d, dict) and "AirPods" in str(d.get("USB Product Name", ""))}


def apple_types():
    """Apple Bluetooth product ID -> (type identifier, description), from CoreTypes."""
    types = dict(OLDER)
    for path in glob.glob(CORETYPES):
        # one odd system file must not hide the widget
        try:
            with open(path, "rb") as f:
                data = f.read()
            if PRODUCT_TAG.encode() not in data:
                continue
            for declaration in plistlib.loads(data).get("UTExportedTypeDeclarations") or []:
                tags = (declaration.get("UTTypeTagSpecification") or {}).get(PRODUCT_TAG) or []
                for tag in [tags] if isinstance(tags, str) else tags:
                    vendor, _, product = str(tag).partition(":")
                    if vendor == str(APPLE) and product.isdigit():
                        types[int(product)] = (str(declaration.get("UTTypeIdentifier", "")),
                                               declaration.get("UTTypeDescription"))
        except (OSError, ValueError, AttributeError, TypeError):
            continue
    return types


def airpods_model(types, info):
    """(model, SF Symbol) of AirPods Pro or AirPods Max, else None."""
    try:
        if int(info.get("device_vendorID", ""), 16) != APPLE:
            return None
        identifier, description = types.get(int(info.get("device_productID", ""), 16), ("", None))
    except (TypeError, ValueError):
        return None
    for prefix, family, symbol in FAMILIES:
        if identifier.startswith(prefix):
            return description or family, symbol
    return None


def connected():
    """(name, model, symbol, {battery part: percent}, on a cable) for each
    connected AirPods Pro or Max."""
    found = []
    report = run_json(["/usr/sbin/system_profiler", "SPBluetoothDataType", "-json"]) or {}
    types, live, cables = None, None, None
    for controller in report.get("SPBluetoothDataType") or []:
        for device in controller.get("device_connected") or []:
            for name, info in device.items():
                # a BLE entry of the same device has no product ID
                if "device_productID" not in info:
                    continue
                types = types if types is not None else apple_types()
                model = airpods_model(types, info)
                if not model:
                    continue
                battery = {}
                for key, value in info.items():
                    part = key.removeprefix("device_batteryLevel")
                    if part != key and str(value).rstrip("%").isdigit():
                        battery[BATTERY_NAMES.get(part, part)] = int(str(value).rstrip("%"))
                live = live_battery() if live is None else live
                for part, pct in live.get(address(info.get("device_address", "")), {}).items():
                    battery.setdefault(part, pct)
                cables = plugged() if cables is None else cables
                found.append((name, *model, battery, str(info.get("device_serialNumber")) in cables))
    return found


def control_tool():
    return shutil.which("airpods-control", path=os.pathsep.join(
        [os.environ.get("PATH", "")] + EXTRA_PATH))


def listening(tool, name):
    """The current mode and the supported modes, or None."""
    if not tool:
        return None
    reply = run_json([tool, "--device", name, "listening-mode", "list", "--json"])
    if not reply or reply.get("result") != "ok":
        return None
    return reply.get("listeningMode"), reply.get("supportedListeningModes") or []


def device_items(tool, name, model, symbol, battery, cable, modes):
    # "Matt's AirPods Pro" beside "AirPods Pro" says the same thing twice
    named = model.lower() in name.lower() or name.lower() in model.lower()
    items = [{"kind": "device", "name": name, "model": "" if named else model, "symbol": symbol}]
    order = lambda part: BATTERY_ORDER.index(part) if part in BATTERY_ORDER else len(BATTERY_ORDER)
    for part in sorted(battery, key=order):
        pct = battery[part]
        items.append({"kind": "battery", "part": part, "level": "%.2f" % (pct / 100),
                      "percent": "%d%%" % pct, "low": "true" if pct <= LOW else "false"})
    # the plug is about the whole device: on one battery row it read as
    # that side charging, which nothing here can know
    if cable:
        items.append({"kind": "note", "text": "Plugged into this Mac"})
    if modes:
        current, supported = modes
        items.append({"kind": "header", "text": "Noise Control"})
        for mode in supported:
            title, icon = MODES.get(mode, (mode, "circle"))
            items.append({"kind": "mode", "title": title, "icon": icon,
                          "current": "true" if mode == current else "false",
                          "run": " ".join(shlex.quote(a) for a in
                                          [tool, "--device", name, "listening-mode", "set", mode])})
    return items


def widget(devices, tool):
    if not devices:
        return {"text": "", "hidden": True}
    items = []
    for name, model, symbol, battery, cable in devices:
        items += device_items(tool, name, model, symbol, battery, cable, listening(tool, name))
    levels = [pct for *_, battery, _ in devices for part, pct in battery.items() if part != "Case"]
    lowest = min(levels, default=None)
    fields = {"symbol": devices[0][2],
              "battery": "" if lowest is None else "%d%%" % lowest,
              "low": "true" if lowest is not None and lowest <= LOW else "false"}
    return {"text": fields["battery"], "fields": fields, "lists": {"items": items}}


def main():
    sys.dont_write_bytecode = True
    print(json.dumps(widget(connected(), control_tool())))


if __name__ == "__main__":
    main()
