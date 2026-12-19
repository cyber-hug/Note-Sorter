import AppKit

// Render the two halves of the Note Sorter mark in the Dock icon.
let dir = URL(fileURLWithPath: CommandLine.arguments[1])
for size in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let pixels = size * scale
    let image = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
      samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
      bytesPerRow: 0, bitsPerPixel: 0)!
    let c = NSGraphicsContext(bitmapImageRep: image)!.cgContext
    c.scaleBy(x: CGFloat(pixels) / 48, y: CGFloat(pixels) / 48)
    c.setFillColor(CGColor(srgbRed: 0.13, green: 0.30, blue: 0.97, alpha: 1))
    c.addPath(
      CGPath(
        roundedRect: CGRect(x: 4, y: 4, width: 40, height: 40), cornerWidth: 9, cornerHeight: 9,
        transform: nil))
    c.fillPath()
    c.translateBy(x: 12, y: 36)
    c.scaleBy(x: 0.75, y: -0.75)
    c.setFillColor(CGColor(gray: 1, alpha: 1))
    c.move(to: CGPoint(x: 1, y: 27))
    c.addLine(to: CGPoint(x: 1, y: 17))
    c.addQuadCurve(to: CGPoint(x: 19, y: 2), control: CGPoint(x: 1, y: 2))
    c.addLine(to: CGPoint(x: 26, y: 2))
    c.closePath()
    c.move(to: CGPoint(x: 6, y: 30))
    c.addLine(to: CGPoint(x: 31, y: 5))
    c.addLine(to: CGPoint(x: 31, y: 15))
    c.addQuadCurve(to: CGPoint(x: 13, y: 30), control: CGPoint(x: 31, y: 30))
    c.closePath()
    c.fillPath()
    let name = "icon_\(size)x\(size)" + (scale == 2 ? "@2x" : "") + ".png"
    try image.representation(using: .png, properties: [:])!.write(
      to: dir.appendingPathComponent(name))
  }
}
