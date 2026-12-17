// Draws the app icon: the endod berry on soft white, with gold below and a bubble rising.
import AppKit

let out = CommandLine.arguments[1]
func color(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: a) }
func draw(_ px: Int) -> Data {
  let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  let c = NSGraphicsContext(bitmapImageRep: rep)!.cgContext
  c.scaleBy(x: Double(px) / 1024, y: Double(px) / 1024)
  let space = CGColorSpace(name: CGColorSpace.sRGB)!
  let box = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 186, cornerHeight: 186, transform: nil)
  c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: color(0, 0, 0, 0.3)); c.addPath(box); c.setFillColor(color(1, 1, 1)); c.fillPath(); c.restoreGState()
  c.addPath(box); c.clip()
  c.drawLinearGradient(CGGradient(colorsSpace: space, colors: [color(1, 1, 1), color(0.93, 0.94, 0.98)] as CFArray, locations: [0, 1])!, start: CGPoint(x: 0, y: 924), end: CGPoint(x: 0, y: 100), options: [])
  let wave = CGMutablePath(); wave.move(to: CGPoint(x: 100, y: 100))
  for x in stride(from: 100.0, through: 924, by: 4) { wave.addLine(to: CGPoint(x: x, y: 360 + sin(x * 0.011) * 26)) }
  wave.addLine(to: CGPoint(x: 924, y: 100))
  c.saveGState(); c.addPath(wave); c.clip()
  c.drawLinearGradient(CGGradient(colorsSpace: space, colors: [color(1, 0.79, 0.24), color(1, 0.58, 0.1)] as CFArray, locations: [0, 1])!, start: CGPoint(x: 200, y: 400), end: CGPoint(x: 700, y: 100), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]); c.restoreGState()
  let mid = CGPoint(x: 500, y: 490), berry = CGMutablePath()
  let lobes = (0..<5).map { i -> CGPoint in let a = Double(i) * 1.2566; return CGPoint(x: mid.x + 138 * sin(a), y: mid.y + 138 * cos(a)) } + [mid]
  for p in lobes { berry.addEllipse(in: CGRect(x: p.x - 136, y: p.y - 136, width: 272, height: 272)) }
  c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: -18), blur: 40, color: color(0.3, 0.05, 0.15, 0.45)); c.addPath(berry); c.setFillColor(color(0.8, 0.15, 0.4)); c.fillPath(using: .winding); c.restoreGState()
  for p in lobes {
    c.saveGState(); c.addEllipse(in: CGRect(x: p.x - 136, y: p.y - 136, width: 272, height: 272)); c.clip()
    c.drawRadialGradient(CGGradient(colorsSpace: space, colors: [color(0.99, 0.42, 0.6), color(0.86, 0.17, 0.43), color(0.52, 0.07, 0.3)] as CFArray, locations: [0, 0.45, 1])!, startCenter: CGPoint(x: p.x - 45, y: p.y + 55), startRadius: 0, endCenter: p, endRadius: 150, options: [.drawsAfterEndLocation]); c.restoreGState()
  }
  c.setStrokeColor(color(0.33, 0.03, 0.18)); c.setLineWidth(27); c.setLineCap(.round)
  for i in 0..<5 { let a = Double(i) * 1.2566; c.move(to: mid); c.addLine(to: CGPoint(x: mid.x + 70 * sin(a), y: mid.y + 70 * cos(a))) }
  c.strokePath()
  for (x, y, r) in [(745.0, 775.0, 62.0), (645, 838, 26)] {
    c.setFillColor(color(1, 1, 1, 0.75)); c.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    c.setStrokeColor(color(0.93, 0.35, 0.56)); c.setLineWidth(r * 0.2); c.strokeEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    c.setFillColor(color(0.96, 0.6, 0.73)); c.fillEllipse(in: CGRect(x: x - r * 0.5, y: y + r * 0.2, width: r * 0.36, height: r * 0.36))
  }
  return rep.representation(using: .png, properties: [:])!
}
try! FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
for s in [16, 32, 128, 256, 512] {
  try! draw(s).write(to: URL(fileURLWithPath: "\(out)/icon_\(s)x\(s).png"))
  try! draw(s * 2).write(to: URL(fileURLWithPath: "\(out)/icon_\(s)x\(s)@2x.png"))
}
