// Posts a mouse-moved event at the pointer's own position. It resets the
// idle time that the screen saver, the lock and chat apps read, and the
// pointer does not move. It does nothing while the screen is locked.
ObjC.import('CoreGraphics');
function run() {
  const session = ObjC.castRefToObject($.CGSessionCopyCurrentDictionary());
  const locked = session.objectForKey('CGSSessionScreenIsLocked');
  if (locked && locked.boolValue) return 'locked';
  const at = $.CGEventGetLocation($.CGEventCreate(null));
  $.CGEventPost($.kCGHIDEventTap, $.CGEventCreateMouseEvent(null, $.kCGEventMouseMoved, at, 0));
  return 'posted';
}
