// Test helper: osascript -l JavaScript pixels.js <picture> [x,y ...] prints the color at each point of a 1024 square, from
// the top left, as RRGGBB or "clear"; then "inside", or "outside" if anything is drawn outside the icon's shape (D56)
ObjC.import("AppKit")
function run([file, ...points]) {
  const S = 1024
  const map = $.NSBitmapImageRep.alloc.initWithBitmapDataPlanesPixelsWidePixelsHighBitsPerSampleSamplesPerPixelHasAlphaIsPlanarColorSpaceNameBytesPerRowBitsPerPixel(
    null, S, S, 8, 4, true, false, $.NSDeviceRGBColorSpace, 0, 0)
  $.NSGraphicsContext.setCurrentContext($.NSGraphicsContext.graphicsContextWithBitmapImageRep(map))
  $.NSImage.alloc.initWithContentsOfFile(file).drawInRectFromRectOperationFraction($.NSMakeRect(0, 0, S, S), $.NSZeroRect, 1, 1)
  const at = (x, y) => { const c = map.colorAtXY(x, y); return [c.redComponent, c.greenComponent, c.blueComponent, c.alphaComponent] }
  const words = points.map(p => {
    const c = at(...p.split(",").map(Number))
    return c[3] < 0.5 ? "clear" : c.slice(0, 3).map(v => Math.round(v * 255).toString(16).padStart(2, "0")).join("").toUpperCase()
  })
  let out = false
  for (let i = 0; i < S && !out; i += 4)
    for (const [x, y] of [[i, 95], [i, 928], [95, i], [928, i], [i, 40], [i, 984], [40, i], [984, i]]) if (at(x, y)[3] > 0.02) out = true
  // Just past each round corner
  for (const [x, y] of [[125, 125], [898, 125], [125, 898], [898, 898]]) if (at(x, y)[3] > 0.02) out = true
  return [...words, out ? "outside" : "inside"].join(" ")
}
