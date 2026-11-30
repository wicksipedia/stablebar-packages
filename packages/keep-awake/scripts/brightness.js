// brightness.js get | set <0-1>: the brightness of the built-in display,
// through the private DisplayServices framework that the brightness keys use.
// Prints nothing when the Mac has no built-in display on line.
ObjC.import('AppKit');
ObjC.import('CoreGraphics');
function builtin() {
  const screens = $.NSScreen.screens;
  for (let i = 0; i < screens.count; i++) {
    const id = screens.objectAtIndex(i).deviceDescription.objectForKey('NSScreenNumber').unsignedIntValue;
    if ($.CGDisplayIsBuiltin(id)) return id;
  }
  return null;
}
function run(argv) {
  if (!$.NSBundle.bundleWithPath('/System/Library/PrivateFrameworks/DisplayServices.framework').load) return '';
  ObjC.bindFunction('DisplayServicesGetBrightness', ['int', ['unsigned int', 'float *']]);
  ObjC.bindFunction('DisplayServicesSetBrightness', ['int', ['unsigned int', 'float']]);
  const id = builtin();
  if (id === null) return '';
  if (argv[0] === 'set') return $.DisplayServicesSetBrightness(id, parseFloat(argv[1])) === 0 ? 'ok' : '';
  const value = Ref('float');
  return $.DisplayServicesGetBrightness(id, value) === 0 ? String(value[0]) : '';
}
