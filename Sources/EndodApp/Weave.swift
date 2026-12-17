import CoreGraphics
import Foundation

let tau = Double.pi * 2
func rnd(_ n: Double) -> Double { let x = sin(n * 127.1 + 11.7) * 43758.5453; return x - x.rounded(.down) }
func cl(_ v: Double, _ a: Double = 0, _ b: Double = 1) -> Double { min(b, max(a, v)) }
func mix(_ a: Double, _ b: Double, _ k: Double) -> Double { a + (b - a) * k }

extension CGContext {
  func fill(_ c: RGB) { setFillColor(red: c.r, green: c.g, blue: c.b, alpha: 1) }
  func stroke(_ c: RGB, _ w: Double) { setStrokeColor(red: c.r, green: c.g, blue: c.b, alpha: 1); setLineWidth(w) }
  func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ c: RGB) { fill(c); fill(CGRect(x: x, y: y, width: w, height: h)) }
  func dot(_ x: Double, _ y: Double, _ r: Double, _ c: RGB) { fill(c); fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)) }
  func line(_ points: [CGPoint]) { guard let f = points.first else { return }; beginPath(); move(to: f); for p in points.dropFirst() { addLine(to: p) }; strokePath() }
  func round(_ r: CGRect, _ k: Double, _ c: RGB) { fill(c); addPath(CGPath(roundedRect: r, cornerWidth: min(k, r.width / 2), cornerHeight: min(k, r.height / 2), transform: nil)); fillPath() }
}

/// The woven pieces every page is drawn with. All drawing is in points, with y going down.
enum Weave {
  static func diamond(_ g: CGContext, _ x: Double, _ y: Double, _ r: Double, _ c: RGB, sy: Double = 1) {
    guard r > 0.05 else { return }
    g.fill(c); g.beginPath()
    g.move(to: CGPoint(x: x, y: y - r * sy)); g.addLine(to: CGPoint(x: x + r, y: y)); g.addLine(to: CGPoint(x: x, y: y + r * sy)); g.addLine(to: CGPoint(x: x - r, y: y))
    g.closePath(); g.fillPath()
  }

  /// One woven band: netela dashes at both edges, one Ethiopian border motif between them.
  /// Kinds: stepped diamonds with a bowtie, chevrons, the meskel knot, a triangle border, arrows.
  static func band(_ g: CGContext, y: Double, h: Double, k: Int, col: RGB, goes: Bool, w: Double) {
    let ink = Ink.ink, cream = Ink.paper3, c = goes ? Ink.go : col, e = min(8, max(2, h * 0.13))
    g.saveGState(); defer { g.restoreGState() }
    g.clip(to: CGRect(x: 0, y: y, width: w, height: h))
    g.rect(0, y, w, h, c)
    func dash(_ yy: Double) {
      g.rect(0, yy, w, e, ink); g.fill(cream)
      var x = 2.0; while x < w { g.fill(CGRect(x: x, y: yy + e * 0.28, width: 5, height: e * 0.44)); x += 10 }
    }
    dash(y); dash(y + h - e)
    let top = y + e, hh = h - e * 2, m = top + hh / 2, li = c.light && !goes, fg = li ? ink : cream, acc = goes ? ink : li ? Ink.cobalt : Ink.marigold, p = max(26, hh * 1.1)
    let kind = ((k % 5) + 5) % 5
    guard hh > 9 else { return }
    var x = (w / 2).truncatingRemainder(dividingBy: p) - p
    while x < w + p {
      switch kind {
      case 0:
        let r = hh * 0.46
        diamond(g, x, m, r, ink); diamond(g, x, m, r * 0.8, acc); diamond(g, x, m, r * 0.62, ink); diamond(g, x, m, r * 0.46, c)
        g.fill(fg); g.beginPath()
        for s in [-1.0, 1.0] { g.move(to: CGPoint(x: x + s * r * 0.34, y: m - r * 0.24)); g.addLine(to: CGPoint(x: x, y: m)); g.addLine(to: CGPoint(x: x + s * r * 0.34, y: m + r * 0.24)); g.closePath() }
        g.fillPath(); diamond(g, x + p / 2, m, hh * 0.08, fg)
      case 1:
        g.stroke(fg, max(1.6, hh * 0.09)); g.setLineJoin(.miter); g.beginPath()
        for u in [-1.0, 0, 1] { let yy = m + u * hh * 0.27; g.move(to: CGPoint(x: x - p / 2, y: yy + hh * 0.1)); g.addLine(to: CGPoint(x: x, y: yy - hh * 0.1)); g.addLine(to: CGPoint(x: x + p / 2, y: yy + hh * 0.1)) }
        g.strokePath(); diamond(g, x + p / 2, m, hh * 0.1, acc, sy: 1.3)
      case 2:
        let s = hh * 0.13
        g.fill(fg)
        for (a, b) in [(0.0, 0.0), (0, -1), (0, 1), (-1, 0), (1, 0)] { g.fill(CGRect(x: x + a * s * 2 - s / 2, y: m + b * s * 2 - s / 2, width: s, height: s)) }
        g.stroke(fg, s * 0.5)
        for (a, b) in [(1.0, 1.0), (1, -1), (-1, 1), (-1, -1)] { g.stroke(CGRect(x: x + a * s * 2 - s * 0.7, y: m + b * s * 2 - s * 0.7, width: s * 1.4, height: s * 1.4)) }
        diamond(g, x + p / 2, m, hh * 0.12, acc)
      case 3:
        g.fill(fg); g.beginPath()
        for u in 0..<3 {
          let xx = x + Double(u) * p / 3
          g.move(to: CGPoint(x: xx, y: top + 1)); g.addLine(to: CGPoint(x: xx + p / 6, y: m - 1)); g.addLine(to: CGPoint(x: xx + p / 3, y: top + 1)); g.closePath()
          g.move(to: CGPoint(x: xx + p / 6, y: top + hh - 1)); g.addLine(to: CGPoint(x: xx + p / 3, y: m + 1)); g.addLine(to: CGPoint(x: xx + p / 2, y: top + hh - 1)); g.closePath()
        }
        g.fillPath(); diamond(g, x, m, hh * 0.1, acc)
      default:
        g.fill(fg); g.beginPath()
        for u in [0.0, 0.5] {
          let xx = x + u * p
          g.move(to: CGPoint(x: xx - hh * 0.1, y: m - hh * 0.32)); g.addLine(to: CGPoint(x: xx + hh * 0.22, y: m)); g.addLine(to: CGPoint(x: xx - hh * 0.1, y: m + hh * 0.32)); g.addLine(to: CGPoint(x: xx + hh * 0.02, y: m)); g.closePath()
        }
        g.fillPath(); g.rect(x - p / 2, m - 0.9, p, 1.8, acc)
      }
      x += p
    }
  }

  /// A band drawn once and kept as a picture.
  nonisolated(unsafe) private static var images: [String: CGImage] = [:]
  static func bandImage(w: Double, h: Double, k: Int, col: RGB, goes: Bool) -> CGImage? {
    let w = max(1, w.rounded()), h = max(1, h.rounded())
    let key = "\(w) \(h) \(k) \(col.r) \(col.g) \(col.b) \(goes)"
    if let i = images[key] { return i }
    guard let g = bitmap(w, h) else { return nil }
    band(g, y: 0, h: h, k: k, col: col, goes: goes, w: w)
    let image = g.makeImage()
    if images.count > 400 { images.removeAll() }
    images[key] = image
    return image
  }

  /// A drawing surface at twice the size, with y going down like the rest.
  static func bitmap(_ w: Double, _ h: Double, scale: Double = 2) -> CGContext? {
    guard let g = CGContext(data: nil, width: Int(w * scale), height: Int(h * scale), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    g.translateBy(x: 0, y: h * scale); g.scaleBy(x: scale, y: -scale)
    return g
  }

  /// Draws a picture made by `bitmap`, which is stored upside down for Core Graphics.
  static func draw(_ g: CGContext, _ image: CGImage, _ r: CGRect) {
    g.saveGState(); g.translateBy(x: r.minX, y: r.maxY); g.scaleBy(x: 1, y: -1)
    g.draw(image, in: CGRect(x: 0, y: 0, width: r.width, height: r.height)); g.restoreGState()
  }

  /// Thread texture laid over the stage: a twill weave and a little grain.
  static let twill: CGImage = {
    let g = bitmap(12, 12)!
    g.setLineWidth(1.3)
    for (k0, c) in [(-12.0, (1.0, 1.0, 1.0, 0.13)), (-10.0, (40 / 255.0, 20 / 255.0, 10 / 255.0, 0.1))] {
      g.setStrokeColor(red: c.0, green: c.1, blue: c.2, alpha: c.3)
      var k = k0; while k < 26 { g.beginPath(); g.move(to: CGPoint(x: k, y: 0)); g.addLine(to: CGPoint(x: k + 12, y: 12)); g.strokePath(); k += 4 }
    }
    for n in 0..<24 {
      if n % 2 == 1 { g.setFillColor(red: 1, green: 1, blue: 1, alpha: 0.1) } else { g.setFillColor(red: 30 / 255.0, green: 15 / 255.0, blue: 5 / 255.0, alpha: 0.1) }
      g.fill(CGRect(x: (Double(n) * 7.3).truncatingRemainder(dividingBy: 12), y: (Double(n) * 5.1).truncatingRemainder(dividingBy: 12), width: 1, height: 1))
    }
    return g.makeImage()!
  }()

  /// The grass island things stand on.
  static func ground(_ g: CGContext, _ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double) {
    g.fill(Ink.teal); g.fillEllipse(in: CGRect(x: cx - rx - 26, y: cy + 7 - ry - 9, width: (rx + 26) * 2, height: (ry + 9) * 2))
    g.fill(RGB(0x8ab8a6))
    for k in 0..<9 { let a = Double.pi * (0.12 + Double(k) * 0.095); g.fill(CGRect(x: cx + cos(a) * (rx + 14) - 6, y: cy + 7 + sin(a) * (ry + 5), width: 12, height: 2.2)) }
    g.saveGState()
    let island = CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2)
    g.fill(Ink.grass); g.fillEllipse(in: island); g.addEllipse(in: island); g.clip()
    g.stroke(RGB(0x6f9a4e), 3)
    var x = cx - rx - 40; while x < cx + rx { g.line([CGPoint(x: x, y: cy - ry), CGPoint(x: x + 26, y: cy + ry)]); x += 11 }
    g.restoreGState()
  }

  /// The mesob basket the ferns grow out of.
  static func mesob(_ g: CGContext, _ cx: Double, _ top: Double) {
    let lid = CGMutablePath()
    lid.move(to: CGPoint(x: cx - 74, y: top + 64))
    lid.addCurve(to: CGPoint(x: cx, y: top), control1: CGPoint(x: cx - 70, y: top + 14), control2: CGPoint(x: cx - 30, y: top))
    lid.addCurve(to: CGPoint(x: cx + 74, y: top + 64), control1: CGPoint(x: cx + 30, y: top), control2: CGPoint(x: cx + 70, y: top + 14))
    lid.closeSubpath()
    g.saveGState(); g.fill(Ink.paper3); g.addPath(lid); g.fillPath(); g.addPath(lid); g.clip(); g.translateBy(x: cx - 80, y: 0)
    for (k, c) in [Ink.marigold, Ink.cobalt, Ink.forest].enumerated() { band(g, y: top + 4 + Double(k) * 20, h: 20, k: k + 1, col: c, goes: false, w: 160) }
    g.restoreGState()
    g.rect(cx - 78, top + 62, 156, 7, Ink.ink)
    g.fill(Ink.marigold); g.beginPath()
    g.move(to: CGPoint(x: cx - 52, y: top + 69)); g.addLine(to: CGPoint(x: cx + 52, y: top + 69)); g.addLine(to: CGPoint(x: cx + 24, y: top + 94)); g.addLine(to: CGPoint(x: cx - 24, y: top + 94)); g.fillPath()
    g.stroke(RGB(0xb98a1f), 2)
    for k in -4...4 { g.line([CGPoint(x: cx + Double(k) * 11, y: top + 70), CGPoint(x: cx + Double(k) * 5.2, y: top + 93)]) }
    g.saveGState(); g.beginPath()
    g.move(to: CGPoint(x: cx - 24, y: top + 94)); g.addLine(to: CGPoint(x: cx + 24, y: top + 94)); g.addLine(to: CGPoint(x: cx + 58, y: top + 116)); g.addLine(to: CGPoint(x: cx - 58, y: top + 116)); g.closePath(); g.clip()
    g.translateBy(x: cx - 60, y: 0); band(g, y: top + 94, h: 22, k: 3, col: Ink.teal, goes: false, w: 120)
    g.restoreGState()
  }

  /// A coin: a gold diamond that turns as it flies.
  static func token(_ g: CGContext, _ x: Double, _ y: Double, _ s: Double, _ turn: Double) {
    g.saveGState(); g.translateBy(x: x, y: y); g.scaleBy(x: max(0.15, abs(cos(turn))), y: 1)
    diamond(g, 0, 0, s + 2.5, Ink.ink); diamond(g, 0, 0, s, Ink.marigold); diamond(g, 0, 0, s * 0.5, Ink.paper3)
    g.restoreGState()
  }
}
