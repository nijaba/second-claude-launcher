// Draws the app's icon: the installed Claude's icon with a round badge, bottom right. Claude.app is only read.
// osascript -l JavaScript icon.js <Claude.app> <out.png> <badge text> <#RRGGBB>
ObjC.import("AppKit")

function run(argv) {
  const [app, out, text, color] = argv
  const S = 1024, rect = $.NSMakeRect
  const part = i => parseInt(color.slice(i, i + 2), 16) / 255

  const icon = $.NSWorkspace.sharedWorkspace.iconForFile(app)
  icon.setSize($.NSMakeSize(S, S))
  const image = $.NSImage.alloc.initWithSize($.NSMakeSize(S, S))
  image.lockFocus
  icon.drawInRectFromRectOperationFraction(rect(0, 0, S, S), rect(0, 0, 0, 0), 2, 1)    // 2: source over

  // A white ring, a colored disc, then the text
  $.NSColor.whiteColor.setFill
  $.NSBezierPath.bezierPathWithOvalInRect(rect(524, 44, 456, 456)).fill
  $.NSColor.colorWithSRGBRedGreenBlueAlpha(part(1), part(3), part(5), 1).setFill
  $.NSBezierPath.bezierPathWithOvalInRect(rect(548, 68, 408, 408)).fill
  const look = $.NSMutableDictionary.alloc.init
  look.setObjectForKey($.NSFont.boldSystemFontOfSize([0, 260, 224, 164][text.length]), $("NSFont"))
  look.setObjectForKey($.NSColor.whiteColor, $("NSColor"))
  const label = $(text), size = label.sizeWithAttributes(look)
  label.drawAtPointWithAttributes($.NSMakePoint(752 - size.width / 2, 272 - size.height / 2), look)
  image.unlockFocus

  const bitmap = $.NSBitmapImageRep.imageRepWithData(image.TIFFRepresentation)
  const png = bitmap.representationUsingTypeProperties(4, $.NSDictionary.dictionary)    // 4: PNG
  if (!png.writeToFileAtomically(out, true)) throw new Error("Could not draw the icon")
}
