// Draws the disk image window's background: paper, a woven band, dots and an arrow from Endod to Applications.
// swift scripts/dmg-background.swift <folder>  writes background.png and background@2x.png there.
import AppKit

let W = 640.0, H = 480.0
func rgb(_ h: Int) -> NSColor { NSColor(srgbRed: Double(h >> 16 & 255) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255, alpha: 1) }
let paper = rgb(0xf7ecd3), paper3 = rgb(0xfbf4e2), ink = rgb(0x2b1f1c), soft = rgb(0x6a564c), go = rgb(0xff5b35), marigold = rgb(0xe9b231), forest = rgb(0x3e6b3c), cobalt = rgb(0x3b4ba3), teal = rgb(0x4f9a92)

func draw(scale: Double) -> Data {
  let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W * scale), pixelsHigh: Int(H * scale), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  rep.size = NSSize(width: W, height: H)
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
  let g = NSGraphicsContext.current!.cgContext
  // Top-left origin, like the Finder window.
  g.translateBy(x: 0, y: H); g.scaleBy(x: 1, y: -1)
  func fill(_ c: NSColor, _ r: CGRect) { g.setFillColor(c.cgColor); g.fill(r) }
  func diamond(_ x: Double, _ y: Double, _ r: Double, _ c: NSColor) {
    g.beginPath(); g.move(to: CGPoint(x: x, y: y - r)); g.addLine(to: CGPoint(x: x + r, y: y)); g.addLine(to: CGPoint(x: x, y: y + r)); g.addLine(to: CGPoint(x: x - r, y: y)); g.closePath()
    g.setFillColor(c.cgColor); g.fillPath()
  }

  fill(paper3, CGRect(x: 0, y: 0, width: W, height: H))

  // The woven band along the top.
  fill(ink, CGRect(x: 0, y: 0, width: W, height: 34))
  fill(marigold, CGRect(x: 0, y: 7, width: W, height: 20))
  let colors = [cobalt, go, forest, teal]
  for (i, x) in stride(from: 10.0, to: W, by: 20).enumerated() {
    diamond(x, 17, 8, ink); diamond(x, 17, 4.5, colors[i % colors.count])
  }
  for x in stride(from: 0.0, to: W, by: 8) { fill(paper3, CGRect(x: x + 2, y: 2, width: 4, height: 2)); fill(paper3, CGRect(x: x + 2, y: 30, width: 4, height: 2)) }

  // Dots and an arrow between the two icons (Endod sits at x 170, Applications at x 470, both at y 200).
  for (i, c) in [go, marigold, forest].enumerated() {
    let x = 266.0 + Double(i) * 34, r = 11.0
    g.setFillColor(ink.cgColor); g.fillEllipse(in: CGRect(x: x - r + 2, y: 186 - r + 2, width: r * 2, height: r * 2))
    g.setFillColor(c.cgColor); g.fillEllipse(in: CGRect(x: x - r, y: 186 - r, width: r * 2, height: r * 2))
    g.setStrokeColor(ink.cgColor); g.setLineWidth(2.5); g.strokeEllipse(in: CGRect(x: x - r, y: 186 - r, width: r * 2, height: r * 2))
  }
  let arrow = CGMutablePath()
  arrow.move(to: CGPoint(x: 360, y: 170)); arrow.addLine(to: CGPoint(x: 386, y: 186)); arrow.addLine(to: CGPoint(x: 360, y: 202)); arrow.closeSubpath()
  g.saveGState(); g.translateBy(x: 3, y: 3); g.addPath(arrow); g.setFillColor(ink.cgColor); g.fillPath(); g.restoreGState()
  g.addPath(arrow); g.setFillColor(go.cgColor); g.fillPath()
  g.addPath(arrow); g.setStrokeColor(ink.cgColor); g.setLineWidth(2.5); g.setLineJoin(.round); g.strokePath()

  // Words. Text draws right side up in a flipped context.
  NSGraphicsContext.current = NSGraphicsContext(cgContext: g, flipped: true)
  func text(_ s: String, _ y: Double, _ font: NSFont, _ color: NSColor, kern: Double = 0) {
    let p = NSMutableParagraphStyle(); p.alignment = .center
    NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: color, .paragraphStyle: p, .kern: kern]).draw(in: CGRect(x: 20, y: y, width: W - 40, height: 40))
  }
  let title = NSFont.systemFont(ofSize: 26, weight: .black)
  let compressed = NSFont(descriptor: title.fontDescriptor.addingAttributes([.traits: [NSFontDescriptor.TraitKey.width: -0.4, .weight: NSFont.Weight.black]]), size: 26) ?? title
  text("DRAG ENDOD TO APPLICATIONS", 56, compressed, ink, kern: 0.5)
  // The bottom 40 points stay empty: a Finder path bar, if shown, covers them.
  // Endod isn't signed by a known developer yet, so macOS stops it the first time. These are the steps that let it open.
  fill(ink, CGRect(x: 0, y: H - 166, width: W, height: 166))
  text("IF MACOS SAYS ENDOD CAN'T BE OPENED", H - 156, NSFont.monospacedSystemFont(ofSize: 10.5, weight: .semibold), marigold, kern: 1.4)
  func step(_ n: String, _ s: String, _ y: Double) {
    let p = NSMutableParagraphStyle(); p.alignment = .left
    NSAttributedString(string: n, attributes: [.font: NSFont.monospacedSystemFont(ofSize: 13, weight: .bold), .foregroundColor: go]).draw(at: CGPoint(x: 56, y: y))
    NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: 13, weight: .medium), .foregroundColor: paper, .paragraphStyle: p]).draw(in: CGRect(x: 82, y: y, width: W - 120, height: 40))
  }
  step("1", "Open Endod from Applications once, and click OK when macOS stops it.", H - 132)
  step("2", "Open System Settings, then Privacy & Security. Scroll down to Security.", H - 108)
  step("3", "Next to \u{201C}Endod was blocked\u{201D}, click Open Anyway, then Open. Only needed once.", H - 84)
  text("Made by @NotTesfamichael · github.com/NotTesfamichael/endod", H - 56, NSFont.monospacedSystemFont(ofSize: 10, weight: .medium), rgb(0xcdb99a))
  NSGraphicsContext.restoreGraphicsState()
  _ = soft
  return rep.representation(using: .png, properties: [:])!
}

let folder = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
try! draw(scale: 1).write(to: URL(fileURLWithPath: folder + "/background.png"))
try! draw(scale: 2).write(to: URL(fileURLWithPath: folder + "/background@2x.png"))
