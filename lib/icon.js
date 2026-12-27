// Draws the app's icon: a base with a round badge, bottom right (design D55). Claude.app is only read.
// osascript -l JavaScript icon.js <Claude.app> <out.png> <badge text> <#RRGGBB> <claude|orange|picture> [picture]
ObjC.import("AppKit")

function run(argv) {
  const [app, out, text, color, base, picture] = argv
  const S = 1024, rect = $.NSMakeRect
  const part = i => parseInt(color.slice(i, i + 2), 16) / 255

  const image = $.NSImage.alloc.initWithSize($.NSMakeSize(S, S))
  image.lockFocus
  if (base === "picture") drawPicture(picture)
  else (base === "orange" ? iconInFile(app) : currentIcon(app, S))
    .drawInRectFromRectOperationFraction(rect(0, 0, S, S), rect(0, 0, 0, 0), 2, 1)    // 2: source over

  // A white ring, a colored disc, then the text. All inside the icon's shape, or macOS shrinks the icon (D56).
  $.NSColor.whiteColor.setFill
  $.NSBezierPath.bezierPathWithOvalInRect(rect(496, 128, 400, 400)).fill
  $.NSColor.colorWithSRGBRedGreenBlueAlpha(part(1), part(3), part(5), 1).setFill
  $.NSBezierPath.bezierPathWithOvalInRect(rect(517, 149, 358, 358)).fill
  const look = $.NSMutableDictionary.alloc.init
  const label = $(text), font = [0, 228, 196, 144][text.length]
  look.setObjectForKey($.NSFont.boldSystemFontOfSize(font), $("NSFont"))
  // Black on a light color, white on a dark one, as the border's label (D61)
  const light = 0.299 * part(1) + 0.587 * part(3) + 0.114 * part(5) > 0.65
  look.setObjectForKey(light ? $.NSColor.blackColor : $.NSColor.whiteColor, $("NSColor"))
  // Wide text, such as WWW, is made smaller to stay on the disc
  const fits = Math.min(1, 310 / label.sizeWithAttributes(look).width)
  look.setObjectForKey($.NSFont.boldSystemFontOfSize(font * fits), $("NSFont"))
  const size = label.sizeWithAttributes(look)
  label.drawAtPointWithAttributes($.NSMakePoint(696 - size.width / 2, 328 - size.height / 2), look)
  image.unlockFocus

  const bitmap = $.NSBitmapImageRep.imageRepWithData(image.TIFFRepresentation)
  const png = bitmap.representationUsingTypeProperties(4, $.NSDictionary.dictionary)    // 4: PNG
  if (!png.writeToFileAtomically(out, true)) throw new Error("Could not draw the icon")
}

// As macOS shows it now, which can change with light and dark mode
function currentIcon(app, S) {
  const icon = $.NSWorkspace.sharedWorkspace.iconForFile(app)
  icon.setSize($.NSMakeSize(S, S))
  return icon
}

// The one in the file that the app names
function iconInFile(app) {
  const bundle = $.NSBundle.bundleWithPath(app)
  const name = bundle.isNil() ? undefined : ObjC.unwrap(bundle.objectForInfoDictionaryKey("CFBundleIconFile"))
  if (!name) throw new Error("Claude.app names no icon file")
  const icon = $.NSImage.alloc.initWithContentsOfFile(
    `${ObjC.unwrap(bundle.resourcePath)}/${name}${name.endsWith(".icns") ? "" : ".icns"}`)
  if (icon.isNil() || !icon.isValid) throw new Error("Claude.app's icon file can't be read")
  return icon
}

// The middle square of the picture, cut to the icon's shape. White shows through a transparent one.
function drawPicture(file) {
  const picture = $.NSImage.alloc.initWithContentsOfFile(file)
  if (picture.isNil() || !picture.isValid) throw new Error("Not a picture")
  const { width, height } = picture.size, side = Math.min(width, height)
  const shape = $.NSMakeRect(100, 100, 824, 824)
  $.NSGraphicsContext.saveGraphicsState
  $.NSBezierPath.bezierPathWithRoundedRectXRadiusYRadius(shape, 185, 185).addClip
  $.NSColor.whiteColor.setFill
  $.NSRectFill(shape)
  $.NSGraphicsContext.currentContext.setImageInterpolation(3)    // 3: high
  picture.drawInRectFromRectOperationFraction(shape, $.NSMakeRect((width - side) / 2, (height - side) / 2, side, side), 2, 1)
  $.NSGraphicsContext.restoreGraphicsState
}
