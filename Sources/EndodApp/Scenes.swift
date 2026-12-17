import SwiftUI

/// What a scene shows: a share from 0 to 1, and a list of things that are on or off.
struct Facts: Equatable { var share = 0.0; var on: [Bool] = [] }

private let tau = Double.pi * 2
private func rnd(_ i: Int) -> Double { let v = sin(Double(i) * 127.1 + 11.7) * 43758.5453; return v - v.rounded(.down) }
private func circle(_ x: Double, _ y: Double, _ r: Double) -> Path { Path(ellipseIn: CGRect(x: x - r, y: y - r, width: max(0, r * 2), height: max(0, r * 2))) }
private func wave(_ w: Double, _ h: Double, _ y: (Double) -> Double) -> Path {
  Path { p in
    p.move(to: CGPoint(x: 0, y: h))
    for a in stride(from: 0, through: w + 6, by: 6) { p.addLine(to: CGPoint(x: a, y: y(a))) }
    p.addLine(to: CGPoint(x: w + 6, y: h))
  }
}

/// A small moving picture of something real on this Mac.
struct LiveScene: View {
  let page: Page
  let facts: Facts
  var rate = 30.0
  @Environment(\.moving) private var moving

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / rate, paused: !moving)) { time in
      Canvas { c, s in
        draw(&c, s.width, s.height, time.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 10000))
      }
    }
    .allowsHitTesting(false).accessibilityHidden(true)
  }

  private func draw(_ c: inout GraphicsContext, _ w: Double, _ h: Double, _ t: Double) {
    let gold = GraphicsContext.Shading.color(Theme.gold), white = GraphicsContext.Shading.color(.white)
    let f = facts.share
    switch page {
    case .caches, .overview, .map:
      let y = h * (0.92 - 0.5 * f)
      func s(_ a: Double, _ k: Double) -> Double { y + sin(a * 0.03 + t * 1.3 + k) * 5 + sin(a * 0.013 - t * 0.9 + k) * 4 - (k > 0 ? 5 : 0) }
      let fill = GraphicsContext.Shading.linearGradient(Gradient(colors: [Theme.gold, Theme.amber]), startPoint: CGPoint(x: 0, y: y), endPoint: CGPoint(x: 0, y: h))
      c.opacity = 0.35; c.fill(wave(w, h) { s($0, 2) }, with: fill)
      c.opacity = 1; c.fill(wave(w, h) { s($0, 0) }, with: fill)
      for i in 0..<14 {
        let p = (rnd(i) + t * (0.05 + rnd(i + 9) * 0.07)).truncatingRemainder(dividingBy: 1)
        let a = rnd(i + 30) * w + sin(t + Double(i)) * 6, b = h - p * h * 1.05, under = b > s(a, 0)
        c.opacity = under ? 0.5 : (1 - p) * 0.95
        c.fill(circle(a, b, 2 + rnd(i + 50) * 5), with: under ? white : gold)
      }
    case .projects:
      let n = 30
      let points = (0..<n).map { i in (x: (0.06 + rnd(i) * 0.88) * w + sin(t * 0.6 + Double(i * 2)) * 8, y: (0.1 + rnd(i + 70) * 0.82) * h + cos(t * 0.5 + Double(i)) * 7, r: 1.6 + rnd(i + 20) * 4) }
      for i in 0..<n { for j in 0..<i {
        let d = hypot(points[i].x - points[j].x, points[i].y - points[j].y), m = w * 0.17
        if d < m {
          c.opacity = (1 - d / m) * 0.6
          c.stroke(Path { $0.move(to: CGPoint(x: points[i].x, y: points[i].y)); $0.addLine(to: CGPoint(x: points[j].x, y: points[j].y)) }, with: white)
        }
      } }
      for (i, p) in points.enumerated() {
        let g = Double(i) < Double(n) * f
        c.opacity = g ? 1 : 0.9
        c.fill(circle(p.x, p.y, p.r + (g ? 1.5 + sin(t * 3 + Double(i)) : 0)), with: g ? gold : white)
      }
    case .files:
      for i in 0..<9 {
        let p = (rnd(i) + t * 0.028).truncatingRemainder(dividingBy: 1), s = 0.6 + rnd(i + 5) * 0.8
        var d = c
        d.translateBy(x: (0.08 + (Double(i) * 0.618).truncatingRemainder(dividingBy: 1) * 0.84) * w, y: -40 + p * (h + 80))
        d.rotate(by: .radians(sin(t * 0.5 + Double(i)) * 0.35))
        d.opacity = min(1, 0.35 + s * 0.4)
        d.fill(Path(roundedRect: CGRect(x: -14 * s, y: -18 * s, width: 28 * s, height: 36 * s), cornerRadius: 4 * s), with: Double(i) < 9 * f ? gold : white)
        d.opacity = 0.35
        for k in 0..<3 { d.fill(Path(CGRect(x: -8 * s, y: Double(-8 + k * 7) * s, width: (k == 2 ? 10 : 16) * s, height: 2 * s)), with: .color(.black)) }
      }
    case .apps:
      let columns = max(4, (w / 44).rounded()), s = w / (columns + 0.6), rows = max(2, (h / s).rounded(.down))
      for i in 0..<Int(columns * rows) {
        let x = Double(i % Int(columns)), y = Double(i / Int(columns))
        let k = s * (0.62 + 0.1 * sin(t * 1.6 - x * 0.7 - y * 0.6))
        let unused = !facts.on.isEmpty && !facts.on[i % facts.on.count]
        c.opacity = unused ? 1 : 0.28 + 0.45 * rnd(i)
        c.fill(Path(roundedRect: CGRect(x: (x + 0.8) * s - k / 2, y: (y + 0.6) * s + (h - rows * s) / 2 - k / 2, width: k, height: k), cornerRadius: s * 0.2, style: .continuous), with: unused ? gold : white)
      }
    case .startup:
      let lanes = facts.on.prefix(8), g = h / (Double(max(1, lanes.count)) + 0.6)
      for (i, on) in lanes.enumerated() {
        let y = (Double(i) + 0.8) * g
        c.opacity = 0.3; c.fill(Path(CGRect(x: w * 0.04, y: y - 1, width: w * 0.92, height: 2)), with: white)
        guard on else { continue }
        for k in 0..<2 {
          let p = (t * (0.12 + rnd(i) * 0.16) + rnd(i + k * 9) + Double(k) * 0.5).truncatingRemainder(dividingBy: 1), x = w * 0.04 + p * w * 0.92
          let start = max(w * 0.04, x - 60)
          c.opacity = 0.9
          c.fill(Path(roundedRect: CGRect(x: start, y: y - 2.5, width: max(0, x - start), height: 5), cornerRadius: 2.5), with: .linearGradient(Gradient(colors: [.white.opacity(0), .white]), startPoint: CGPoint(x: x - 60, y: 0), endPoint: CGPoint(x: x, y: 0)))
          c.fill(circle(x, y, 4), with: white)
        }
      }
    case .guardian:
      let x = w / 2, y = h * 0.54, r = min(w, h) * 0.4, n = Double(max(1, facts.on.count))
      for k in 1..<4 { c.opacity = 0.22; c.stroke(circle(x, y, r * Double(k) * 0.26), with: white, lineWidth: 1.5) }
      for (i, on) in facts.on.enumerated() {
        let a = Double(i) / n * tau - .pi / 2 + 0.12
        c.opacity = on ? 0.95 : 0.6 + 0.4 * sin(t * 5)
        c.stroke(Path { $0.addArc(center: CGPoint(x: x, y: y), radius: r, startAngle: .radians(a), endAngle: .radians(a + tau / n - 0.24), clockwise: false) }, with: on ? white : gold, style: StrokeStyle(lineWidth: max(5, r * 0.12), lineCap: .round))
      }
      c.opacity = 1
      c.fill(circle(x, y, r * 0.8), with: .conicGradient(Gradient(stops: [.init(color: .white.opacity(0), location: 0.8), .init(color: .white.opacity(0.65), location: 1)]), center: CGPoint(x: x, y: y), angle: .radians(t * 1.2)))
    case .ai:
      for k in 0..<7 {
        let d = Double(k)
        c.opacity = 0.25 + d * 0.1
        c.stroke(Path { p in
          for a in stride(from: 0, through: w + 5, by: 5) {
            let u = a / w, e = pow(sin(min(1, u) * .pi), 2)
            let at = CGPoint(x: a, y: h * 0.5 + e * f * h * 0.36 * sin(u * 9 + t * 1.5 + d * 0.45) * cos(u * 4 - t * 0.8 + d * 0.3) + (d - 3) * 2)
            if a == 0 { p.move(to: at) } else { p.addLine(to: at) }
          }
        }, with: white, lineWidth: 2)
      }
    case .tweaks:
      let columns = max(3, Int((w / 74).rounded())), rows = max(2, Int((h / 42).rounded()))
      for i in 0..<columns * rows {
        let x = (Double(i % columns) + 0.5) * w / Double(columns), y = (Double(i / columns) + 0.5) * h / Double(rows)
        let on = rnd(i + 4) < f, p = on ? 1 : (0.5 + 0.5 * tanh(6 * sin(t * 0.5 + Double(i) * 1.7))) * 0.12
        c.opacity = on ? 0.95 : 0.4
        c.fill(Path(roundedRect: CGRect(x: x - 22, y: y - 11, width: 44, height: 22), cornerRadius: 11), with: white)
        c.opacity = 1
        c.fill(circle(x - 11 + p * 22, y, 8), with: on ? .color(oklch(0.5, 0.2, 282)) : white)
      }
    case .autopilot:
      let x = w * 0.52, y = h / 2, r = min(w, h) * 0.4
      for i in 0..<60 {
        let a = Double(i) / 60 * tau, big = i % 5 == 0
        var p = (t * 0.5 - a).truncatingRemainder(dividingBy: tau); if p < 0 { p += tau }
        c.opacity = 0.3 + 0.7 * max(0, 1 - p / 2.4)
        c.stroke(Path { $0.move(to: CGPoint(x: x + sin(a) * r * (big ? 0.82 : 0.9), y: y - cos(a) * r * (big ? 0.82 : 0.9))); $0.addLine(to: CGPoint(x: x + sin(a) * r, y: y - cos(a) * r)) }, with: white, style: StrokeStyle(lineWidth: big ? 3 : 1.5, lineCap: .round))
      }
      c.opacity = 1
      for (a, l, q) in [(t * 0.5, 0.72, 3.0), (t * 0.5 / 12 + 2, 0.48, 5.0)] {
        c.stroke(Path { $0.move(to: CGPoint(x: x, y: y)); $0.addLine(to: CGPoint(x: x + sin(a) * r * l, y: y - cos(a) * r * l)) }, with: white, style: StrokeStyle(lineWidth: q, lineCap: .round))
      }
      c.fill(circle(x, y, 6), with: f > 0 ? gold : white)
    case .history:
      for k in 0..<5 {
        let d = Double(k), r = min(w, h) * (0.13 + d * 0.085), a = -t * (0.9 - d * 0.13) - d, at = CGPoint(x: w * 0.52, y: h / 2)
        c.opacity = 0.95 - d * 0.15
        c.stroke(Path { $0.addArc(center: at, radius: r, startAngle: .radians(a), endAngle: .radians(a + tau * 0.68), clockwise: false) }, with: white, style: StrokeStyle(lineWidth: 5 - d * 0.6, lineCap: .round))
        c.fill(circle(at.x + cos(a) * r, at.y + sin(a) * r, 6 - d * 0.6), with: white)
      }
    }
  }
}

/// Shown while cleaning. The gold drains as items go, with soap foam on top.
struct Tank: View {
  let left: Double
  @Environment(\.moving) private var moving
  @State private var level = Level()
  final class Level { var now = 1.0 }

  var body: some View {
    TimelineView(.animation(minimumInterval: 1.0 / 60, paused: !moving)) { time in
      Canvas { c, s in
        let t = time.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 10000), w = s.width, h = s.height
        level.now += (left - level.now) * 0.06
        let y = h * (1.02 - 0.84 * level.now)
        let fill = GraphicsContext.Shading.linearGradient(Gradient(colors: [Theme.gold, Theme.amber]), startPoint: CGPoint(x: 0, y: y), endPoint: CGPoint(x: 0, y: h))
        func top(_ a: Double, _ k: Double) -> Double { y + sin(a * 0.02 + t * 3 + k) * 8 * min(1, level.now * 4) + sin(a * 0.011 - t * 2) * 5 - (k > 0 ? 7 : 0) }
        c.opacity = 0.4; c.fill(wave(w, h) { top($0, 2) }, with: fill)
        c.opacity = 1; c.fill(wave(w, h) { top($0, 0) }, with: fill)
        for i in 0..<46 {
          let x = ((Double(i) + 0.5) / 46 + sin(t * 0.6 + Double(i)) * 0.006) * w, r = 6 + rnd(i + 90) * 15 + sin(t * 2 + Double(i)) * 1.2
          let b = top(x, 0) - rnd(i + 31) * 16 - r * 0.3
          c.opacity = 0.88; c.fill(circle(x, b, r), with: .color(.white))
          c.opacity = 0.5; c.stroke(circle(x, b, r - 1), with: .color(i % 3 == 0 ? oklch(0.8, 0.07, 255) : oklch(0.8, 0.09, 355)), lineWidth: 1.2)
        }
        for i in 0..<9 {
          let p = (rnd(i + 5) + t * 0.16).truncatingRemainder(dividingBy: 1)
          c.opacity = 0.75 * (1 - p)
          c.stroke(circle(rnd(i + 22) * w + sin(t * 1.5 + Double(i)) * 8, y - p * y * 1.1, 4 + rnd(i + 12) * 8), with: .color(i % 2 == 0 ? oklch(0.72, 0.1, 255) : oklch(0.72, 0.13, 355)), lineWidth: 1.5)
        }
      }
    }
    .accessibilityHidden(true)
  }
}
