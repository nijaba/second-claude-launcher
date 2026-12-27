// Makes the copy of the user's picture that the app keeps (design D55): its middle square, as a PNG file of 824 px with
// none of the original's details, such as where it was taken.
// osascript -l JavaScript picture.js <picture> <out.png>
ObjC.import("AppKit")

function run([file, out]) {
  const S = 824
  const picture = $.NSImage.alloc.initWithContentsOfFile(file)
  if (picture.isNil() || !picture.isValid) throw new Error("Not a picture")
  const { width, height } = picture.size, side = Math.min(width, height)
  if (!(side > 0)) throw new Error("An empty picture")
  const bitmap = $.NSBitmapImageRep.alloc.initWithBitmapDataPlanesPixelsWidePixelsHighBitsPerSampleSamplesPerPixelHasAlphaIsPlanarColorSpaceNameBytesPerRowBitsPerPixel(
    null, S, S, 8, 4, true, false, $.NSDeviceRGBColorSpace, 0, 0).bitmapImageRepByRetaggingWithColorSpace($.NSColorSpace.sRGBColorSpace)
  const context = $.NSGraphicsContext.graphicsContextWithBitmapImageRep(bitmap)
  context.setImageInterpolation(3)    // 3: high
  $.NSGraphicsContext.setCurrentContext(context)
  picture.drawInRectFromRectOperationFraction($.NSMakeRect(0, 0, S, S),
    $.NSMakeRect((width - side) / 2, (height - side) / 2, side, side), 1, 1)    // 1: copy
  context.flushGraphics
  const png = bitmap.representationUsingTypeProperties(4, $.NSDictionary.dictionary)    // 4: PNG
  if (!png.writeToFileAtomically(out, true)) throw new Error("Could not write the picture")
}
