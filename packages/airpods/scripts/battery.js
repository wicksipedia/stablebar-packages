ObjC.import('IOBluetooth');
const out = [];
const devs = $.IOBluetoothDevice.pairedDevices.js || [];
for (const d of devs) {
  if (!d.isConnected) continue;
  const g = k => { try { const v = d[k]; return typeof v === 'number' ? v : 0 } catch (e) { return 0 } };
  out.push({addr: d.addressString.js, name: d.name.js, single: g('batteryPercentSingle'), left: g('batteryPercentLeft'), right: g('batteryPercentRight'), case: g('batteryPercentCase')});
}
JSON.stringify(out);
