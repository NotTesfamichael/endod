// Draws the app icon: Endod's cat peeking up from the bottom of a paper tile with an ink border.
// Her shapes match CatShape in Sources/EndodApp/App.swift.
import AppKit

let out = CommandLine.arguments[1]
func color(_ hex: UInt32, _ a: Double = 1) -> CGColor {
  CGColor(srgbRed: Double(hex >> 16 & 0xff) / 255, green: Double(hex >> 8 & 0xff) / 255, blue: Double(hex & 0xff) / 255, alpha: a)
}
let ink = color(0x2b1f1c), paper = color(0xf7ecd3), eye = color(0xfbf4e2)
func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

/// The cat in her own 400 by 300 space, y pointing down.
func cat(_ c: CGContext, fine: Bool) {
  for side in [-1.0, 1] {
    func q(_ x: Double, _ y: Double) -> CGPoint { p(200 + (x - 200) * -side, y) }
    c.move(to: q(70, 214)); c.addCurve(to: q(92, 88), control1: q(64, 160), control2: q(70, 118))
    c.addLine(to: q(106, 26)); c.addCurve(to: q(121, 22), control1: q(108, 18), control2: q(116, 17))
    c.addLine(to: q(170, 66)); c.closePath()
    c.setFillColor(ink); c.fillPath()
  }
  c.move(to: p(72, 214)); c.addCurve(to: p(200, 62), control1: p(66, 150), control2: p(96, 64))
  c.addCurve(to: p(328, 214), control1: p(304, 64), control2: p(334, 150)); c.closePath()
  c.setFillColor(ink); c.fillPath()
  c.setLineCap(.round)
  if fine {
    for side in [-1.0, 1] {
      func q(_ x: Double, _ y: Double) -> CGPoint { p(200 + (x - 200) * -side, y) }
      for (y, w, l) in [(74.0, 8.0, 18.0), (88, 10, 22), (102, 10, 18)] {
        let x0 = 106 - (y - 74) * 0.3
        c.move(to: q(x0, y)); c.addQuadCurve(to: q(x0 + l, y + 4), control: q(x0 + w, y - 2))
      }
    }
    c.setStrokeColor(eye); c.setLineWidth(2.6); c.strokePath()
    for i in 0...34 {
      let x = 128 + Double(i) * 4.3, top = 62 + pow((x - 200) / 72, 2) * 12
      let h = 5 + Double((i * 7) % 5) * 1.6, lean = Double((i * 13) % 7 - 3) * 0.7
      c.move(to: p(x, top + 4)); c.addLine(to: p(x + lean, top + 4 - h))
    }
    c.setStrokeColor(ink); c.setLineWidth(2.6); c.strokePath()
  }
  for x in [150.0, 250] {
    c.setFillColor(eye); c.fillEllipse(in: CGRect(x: x - 35, y: 141, width: 70, height: 70))
    c.setFillColor(ink); c.fillEllipse(in: CGRect(x: x - 24, y: 154, width: 48, height: 48))
    c.setFillColor(eye); c.fillEllipse(in: CGRect(x: x + 3, y: 161, width: 14, height: 14))
    if fine { c.fillEllipse(in: CGRect(x: x - 11.6, y: 186.4, width: 5.2, height: 5.2)) }
  }
  c.move(to: p(200, 226)); c.addCurve(to: p(184, 196), control1: p(190, 216), control2: p(178, 206))
  c.addCurve(to: p(200, 197), control1: p(189, 188), control2: p(198, 190))
  c.addCurve(to: p(216, 196), control1: p(202, 190), control2: p(211, 188))
  c.addCurve(to: p(200, 226), control1: p(222, 206), control2: p(210, 216)); c.closePath()
  c.setFillColor(eye); c.fillPath()
  c.move(to: p(200, 226)); c.addLine(to: p(200, 240)); c.addQuadCurve(to: p(182, 248), control: p(194, 252))
  c.move(to: p(200, 240)); c.addQuadCurve(to: p(218, 248), control: p(206, 252))
  c.setStrokeColor(ink); c.setLineWidth(fine ? 4.5 : 7); c.strokePath()
  for side in [-1.0, 1] {
    func q(_ x: Double, _ y: Double) -> CGPoint { p(200 + (x - 200) * -side, y) }
    c.move(to: q(150, 232)); c.addLine(to: q(40, 224))
    c.move(to: q(150, 242)); c.addLine(to: q(48, 256))
    c.move(to: q(156, 252)); c.addLine(to: q(70, 288))
  }
  c.setLineWidth(fine ? 4 : 7); c.strokePath()
}

func draw(_ px: Int) -> Data {
  let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  let c = NSGraphicsContext(bitmapImageRep: rep)!.cgContext
  c.scaleBy(x: Double(px) / 1024, y: Double(px) / 1024)
  // Flip so y points down, like the app's drawing.
  c.translateBy(x: 0, y: 1024); c.scaleBy(x: 1, y: -1)
  let box = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 186, cornerHeight: 186, transform: nil)
  c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: 12), blur: 28, color: color(0, 0.3)); c.addPath(box); c.setFillColor(paper); c.fillPath(); c.restoreGState()
  c.saveGState(); c.addPath(box); c.clip()
  // The cat fills the lower part of the tile, peeking up over its bottom edge.
  c.translateBy(x: 512 - 200 * 2.05, y: 924 - 296 * 2.05); c.scaleBy(x: 2.05, y: 2.05)
  cat(c, fine: px >= 64)
  c.restoreGState()
  c.addPath(CGPath(roundedRect: CGRect(x: 118, y: 118, width: 788, height: 788), cornerWidth: 168, cornerHeight: 168, transform: nil))
  c.setStrokeColor(ink); c.setLineWidth(36); c.strokePath()
  return rep.representation(using: .png, properties: [:])!
}
try! FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
for s in [16, 32, 128, 256, 512] {
  try! draw(s).write(to: URL(fileURLWithPath: "\(out)/icon_\(s)x\(s).png"))
  try! draw(s * 2).write(to: URL(fileURLWithPath: "\(out)/icon_\(s)x\(s)@2x.png"))
}
