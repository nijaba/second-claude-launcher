// Draws Secundau's own icon: a window, and a second one in front of it. Nothing of Claude's icon is used.
// osascript -l JavaScript icon.js <out.png>
ObjC.import("AppKit")

function run(argv) {
  const S = 1024, rect = $.NSMakeRect
  const color = (hex, alpha) => $.NSColor.colorWithSRGBRedGreenBlueAlpha(
    parseInt(hex.slice(0, 2), 16) / 255, parseInt(hex.slice(2, 4), 16) / 255, parseInt(hex.slice(4, 6), 16) / 255, alpha)
  const round = (x, y, w, h, r) => $.NSBezierPath.bezierPathWithRoundedRectXRadiusYRadius(rect(x, y, w, h), r, r)
  const bitmap = $.NSBitmapImageRep.alloc.initWithBitmapDataPlanesPixelsWidePixelsHighBitsPerSampleSamplesPerPixelHasAlphaIsPlanarColorSpaceNameBytesPerRowBitsPerPixel(
    null, S, S, 8, 4, true, false, $.NSCalibratedRGBColorSpace, 0, 0)
  $.NSGraphicsContext.setCurrentContext($.NSGraphicsContext.graphicsContextWithBitmapImageRep(bitmap))

  // The Mac's usual icon shape: 824 on a square of 1024
  $.NSGradient.alloc.initWithStartingColorEndingColor(color("1B2A4A", 1), color("0B7F7A", 1))
    .drawInBezierPathAngle(round(100, 100, 824, 824, 186), 60)

  // The first window, behind
  color("FFFFFF", 0.38).setFill
  round(236, 420, 400, 340, 52).fill

  // The second, in front, with a gap around it so that both read at small sizes
  $.NSGradient.alloc.initWithStartingColorEndingColor(color("164C5C", 1), color("125F69", 1))
    .drawInBezierPathAngle(round(360, 236, 456, 396, 80), 60)
  color("FFFFFF", 1).setFill
  round(388, 264, 400, 340, 52).fill

  const look = $.NSMutableDictionary.alloc.init
  look.setObjectForKey($.NSFont.systemFontOfSizeWeight(270, 0.56), $("NSFont"))
  look.setObjectForKey(color("0B6F70", 1), $("NSColor"))
  const two = $("2"), size = two.sizeWithAttributes(look)
  two.drawAtPointWithAttributes($.NSMakePoint(588 - size.width / 2, 434 - size.height / 2), look)

  const png = bitmap.representationUsingTypeProperties(4, $.NSDictionary.dictionary)    // 4: PNG
  if (!png.writeToFileAtomically(argv[0], true)) throw new Error("Could not draw the icon")
}
