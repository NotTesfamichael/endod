import AppKit
import EndodCore
import SwiftUI

/// What one thing on the stage shows. Built from the model whenever it changes.
struct Spec: Equatable {
  enum Act: Equatable { case item(String), dir(String), ai(String), model(String), tweak(String), startup(String), check(String), job(Autopilot.Job), entry(String), none }
  var id: String
  var name: String
  var sub = ""
  var gb = 0.0
  var sel = false
  var on = true
  var ok = false
  var lock = false
  var sw = false
  var group = ""
  var age = 0
  var parts: [Bool] = []
  var fixed = false
  var busy = 0.3
  var act = Act.none
  /// On, fixed or put back: 1. Off, needs a fix, or still gone: 0.
  var target: Double {
    if case .entry = act { return on ? 1 : 0 }
    if case .check = act { return ok ? 1 : 0 }
    return sw ? (on ? 1 : 0) : 1
  }
  /// Shown with a size in the label under the pointer.
  var sized: Bool { !sw && gb > 0 }
}

extension Spec.Act {
  /// A Security check, or a History entry.
  var isCheck: Bool { if case .check = self { return true }; return false }
  var isEntry: Bool { if case .entry = self { return true }; return false }
}

/// One thing on the stage, with the numbers that move it.
/// a = chosen, g = being removed, o = on or fixed, h = pointed at, al = how visible.
@MainActor final class Bit {
  let id: String
  var spec: Spec
  var a = 0.0, g = 0.0, o = 1.0, h = 0.0, al = 1.0, grow = 0.0, flip = 1.0, tug = 0.0, ph = 0.0
  var gone = false
  var px: Double?, py = 0.0, hx = 0.0, hy = 0.0, hitR = 0.0, box: CGRect?
  var tx = 0.0, ty = 0.0, r = 0.0
  /// How far the new color has been sewn in, from the middle out.
  var sew = 1.0
  var lastSel: Bool
  /// Bubbles and Blocks: when it last popped or shook, what it was last drawn as, and whether its name had to be shortened.
  var popT = -9.0, nopeT = -9.0
  var lastPick: Bool?
  var cut = false
  var lastOn: Bool
  init(_ s: Spec) { id = s.id; spec = s; a = s.sel && !s.ok ? 1 : 0; o = s.target; lastSel = s.sel; lastOn = s.on }
}

/// A hanging cloth: one woven band for each thing, with plain rows above.
@MainActor final class Cloth {
  static let cols = 91.0, unit = 12.0, plain = 11
  struct Row { let bit: Bit?; let n: Int; var h = 1.0 }
  var rows: [Row] = []
  var bands: [String: (old: CGImage?, new: CGImage?, rows: Int, k: Int)] = [:]
  var key: [String] = []
  var a = 0.0, va = 0.0, b = 0.0, vb = 0.0
  var len = 300.0, x = 0.0, c = 6.0
  /// How many rows are woven so far, and how many plain rows were knitted while the scan was still reading.
  var knit = 0.0, ghost = 0.0, lastT = 0.0
  /// How far down the colours have reached. Rows knitted plain while the scan was reading take their colours
  /// in a quick wave from the top once the facts arrive, while the shuttle carries on below.
  var dye = 0.0
  /// Where the shuttle is this frame, if the cloth is being woven.
  var shuttleAt: CGPoint?
  let name: String
  init(_ name: String) { self.name = name }

  static let head: CGImage? = {
    guard let g = Weave.bitmap(cols * unit, Double(plain) * unit, scale: 1) else { return nil }
    g.rect(0, 0, cols * unit, Double(plain) * unit, Ink.paper3)
    g.rect(0, Double(plain - 3) * unit, cols * unit, unit * 0.5, Ink.ink)
    var x = 0.0; while x < cols * unit { g.rect(x, Double(plain - 2) * unit, 7, unit * 0.55, Ink.ink); x += 14 }
    return g.makeImage()
  }()

  /// Weaves the cloth again when the things on it change.
  func set(_ bits: [Bit], dress: Dress, sizes: Bool) {
    let most = bits.map(\.spec.gb).max() ?? 1, total = bits.reduce(0) { $0 + $1.spec.gb }
    let scale = sizes ? min(84 / 24.9, 150 / max(1, total)) : 0
    let k = bits.map { "\($0.id) \(rowsFor($0, scale, sizes)) \(colorKey($0, dress))" }
    if k == key { return }
    key = k
    _ = most
    var out = (0..<Cloth.plain).map { Row(bit: nil, n: $0) }
    for (n, b) in bits.enumerated() {
      let r = rowsFor(b, scale, sizes), old = bands[b.id]
      let new = Weave.bandImage(w: Cloth.cols * Cloth.unit, h: Double(r) * Cloth.unit, k: n + name.count, col: color(b, dress, n), goes: b.spec.sel && !b.spec.ok && !b.spec.sw)
      let previous = old?.new
      bands[b.id] = (previous != nil && previous !== new && old?.rows == r ? previous : new, new, r, n)
      if previous != nil && previous !== new && old?.rows == r { b.sew = 0 }
      for y in 0...r { out.append(Row(bit: b, n: y, h: rows.first { $0.bit === b && $0.n == y }?.h ?? 0)) }
    }
    rows = out
  }
  private func rowsFor(_ b: Bit, _ scale: Double, _ sizes: Bool) -> Int { sizes ? max(4, Int((b.spec.gb * scale).rounded()) - 1) : 4 }
  private func color(_ b: Bit, _ d: Dress, _ n: Int) -> RGB { b.spec.sw && !b.spec.on ? RGB(0xd9caa6) : d.stay[n % d.stay.count] }
  private func colorKey(_ b: Bit, _ d: Dress) -> String { "\(b.spec.sel && !b.spec.ok && !b.spec.sw) \(b.spec.sw && !b.spec.on)" }

  /// Draws the cloth hanging from y0 and returns where a thread is being pulled out.
  func hang(_ g: CGContext, x: Double, w: Double, c: Double, t: Double, y0: Double, k: Double = 0, still: Bool, knits: Bool = false, loading: Bool = false, go: RGB) -> CGPoint? {
    va = (va - a * 0.006) * 0.972; a += va; vb = (vb - b * 0.018) * 0.965; b += vb
    let dt = min(0.05, max(0, t - lastT)); lastT = t
    let real = Double(rows.count), plain = Double(Cloth.plain)
    if !knits || still { knit = real; dye = real; ghost = 0 }
    else if loading {
      // The scan is still reading: knit the top, then keep knitting plain rows until the facts arrive.
      knit = min(plain, real, knit + dt * 24); dye = knit
      if knit >= min(plain, real) { ghost = min(70, ghost + dt * (2.8 + Double(name.count % 4) * 0.45)) }
    } else {
      // The facts arrived: the shuttle goes on from where it was, so it all reads as one piece of knitting.
      if ghost > 0 { knit = max(knit, min(real, plain + ghost)); ghost = 0 }
      knit = min(real, knit + dt * max(24, real / 2.2))
      dye = min(knit, dye + dt * 90)
    }
    let front = Int((plain + ghost).rounded(.up))
    let drawn = !knits ? rows.count : loading ? max(Int(min(plain, real)), front) : min(rows.count, Int(knit.rounded(.up)))
    var length = 0.0; for n in 0..<drawn { length += n < rows.count && Double(n) < max(knit.rounded(.up), plain) ? rows[n].h * c : c }
    var shuttle: (x: Double, y: Double, right: Bool, from: Double)?
    func sway(_ y: Double) -> Double {
      let u = y / max(80, length)
      return a * pow(u, 1.5) + b * sin(u * 4.2) * u + (still ? 0 : sin(t * 1.15 + k * 0.7 - u * 3.2) * 6 * u * min(1, length / 420))
    }
    var y = 0.0, prev = 0.0, thread: CGPoint?
    let cols = w / c, sx = (Cloth.cols - cols) / 2 * Cloth.unit, total = Double(rows.count), stretch = w / (cols * Cloth.unit)
    _ = total
    for n in 0..<drawn {
      // Rows the shuttle hasn't reached yet are plain undyed weave.
      if n >= rows.count || (knits && Double(n) >= dye.rounded(.up) && Double(n) >= plain) {
        let dx = sway(y), yy = y0 + y, xx = x + dx, front = loading ? plain + ghost : knit
        let u = Double(n) + 1 > front ? cl(front - Double(n)) : 1
        if u <= 0 { continue }
        let right = n % 2 == 1
        g.setFillColor(red: 1, green: 1, blue: 1, alpha: 1)
        g.rect(right ? xx + w * (1 - u) : xx, yy, w * u, c + 0.5, n % 2 == 0 ? RGB(0xebddb9) : RGB(0xe4d3ab))
        if u < 1 { shuttle = (right ? xx + w * (1 - u) : xx + w * u, yy + c / 2, right, right ? xx + w : xx) }
        y += c; prev = dx
        continue
      }
      let r = rows[n], b = r.bit, p = b?.g ?? 0, L = Double((b.map { bands[$0.id]?.rows ?? 0 } ?? 0) + 1)
      let kk = min(cl(L * (1 - p) - Double(b == nil ? 0 : r.n)), cl(knit - Double(n)))
      let right = p == 0 && n % 2 == 1
      let want: Double = b != nil && p >= 1 ? 0 : 1
      rows[n].h += (want - r.h) * 0.16
      let h = rows[n].h * c
      if h < 0.12 { continue }
      let dx = sway(y), yy = y0 + y, xx = x + dx - (b.map { $0.h * 10 } ?? 0)
      if kk > 0 {
        g.saveGState()
        g.setAlpha(b.map { max(0.3, $0.al) } ?? 1)
        g.clip(to: CGRect(x: right ? xx + w * (1 - kk) : xx, y: yy, width: w * kk, height: h + 0.5))
        let dest = CGRect(x: xx - sx * stretch, y: yy, width: Cloth.cols * Cloth.unit * stretch, height: h + 0.5)
        if let b, let band = bands[b.id], r.n < band.rows {
          draw(g, band.old, row: r.n, dest)
          if b.sew < 1, let new = band.new {
            let mid = dest.midX, half = dest.width / 2 * b.sew
            g.clip(to: CGRect(x: mid - half, y: yy, width: half * 2, height: h + 0.5)); draw(g, new, row: r.n, dest)
          }
        } else if b == nil, let head = Cloth.head { draw(g, head, row: r.n, dest) }
        else { g.rect(dest.minX, dest.minY, dest.width, dest.height, Ink.paper3) }
        g.restoreGState()
      }
      if p > 0 && kk > 0 && kk < 1 { thread = CGPoint(x: xx + w * kk, y: yy + h / 2) }
      else if p == 0 && kk > 0 && kk < 1 { shuttle = (right ? xx + w * (1 - kk) : xx + w * kk, yy + h / 2, right, right ? xx + w : xx) }
      let slope = (dx - prev) / max(0.5, h)
      if kk == 1 && abs(slope) > 0.004 {
        if slope > 0 { g.setFillColor(red: 20 / 255, green: 10 / 255, blue: 40 / 255, alpha: min(0.2, slope * 1.2)) } else { g.setFillColor(red: 1, green: 1, blue: 1, alpha: min(0.22, -slope)) }
        g.fill(CGRect(x: xx, y: yy, width: w, height: h + 0.5))
      }
      prev = dx
      if let b, let band = bands[b.id] { b.px = xx + w / 2; b.py = yy - Double(r.n) * h + Double(band.rows) * h / 2; b.box = CGRect(x: xx, y: yy - Double(r.n) * h, width: w, height: Double(band.rows) * h) }
      y += h
    }
    shuttleAt = shuttle.map { CGPoint(x: $0.x, y: $0.y) }
    if let s = shuttle { drawShuttle(g, s, c: c, w: w, y0: y0, length: length, sway: sway(length)) }
    if !knits || (!loading && knit >= real) {
      let e = sway(length), f0 = (va + vb) * 4
      g.setStrokeColor(red: 0xf3 / 255.0, green: 0xe6 / 255.0, blue: 0xc8 / 255.0, alpha: 1); g.setLineWidth(max(1.4, c * 0.2)); g.beginPath()
      var q = 3.0
      while q < w {
        let l = 16 + sin(q * 2.3) * 3, f = (still ? 0 : sin(t * 1.6 + q * 0.08) * 2) + f0
        g.move(to: CGPoint(x: x + q + e, y: y0 + length)); g.addQuadCurve(to: CGPoint(x: x + q + e + f, y: y0 + length + l), control: CGPoint(x: x + q + e + f * 0.3, y: y0 + length + l * 0.6)); q += 6
      }
      g.strokePath()
    }
    len = length
    _ = go
    return thread
  }
  /// The wooden shuttle carrying its thread across the row being woven, with loose warp threads below.
  private func drawShuttle(_ g: CGContext, _ s: (x: Double, y: Double, right: Bool, from: Double), c: Double, w: Double, y0: Double, length: Double, sway: Double) {
    g.saveGState()
    // Warp threads waiting below the cloth.
    g.setStrokeColor(red: 0x8a / 255.0, green: 0x6e / 255.0, blue: 0x55 / 255.0, alpha: 0.55); g.setLineWidth(1)
    var q = 4.0
    while q < w { g.move(to: CGPoint(x: x + sway + q, y: y0 + length)); g.addLine(to: CGPoint(x: x + sway + q + sin(q) * 2, y: y0 + length + 26)); q += 7 }
    g.strokePath()
    // The weft thread back to where the row started.
    g.setStrokeColor(Ink.marigold.cg); g.setLineWidth(1.4)
    g.move(to: CGPoint(x: s.from, y: s.y)); g.addLine(to: CGPoint(x: s.x, y: s.y)); g.strokePath()
    // The shuttle: a little boat of wood with a bobbin.
    let L = 22.0, H = max(6, c * 1.25), x0 = s.right ? s.x - 3 : s.x - L + 3
    let boat = CGMutablePath()
    boat.move(to: CGPoint(x: x0, y: s.y)); boat.addQuadCurve(to: CGPoint(x: x0 + L, y: s.y), control: CGPoint(x: x0 + L / 2, y: s.y - H))
    boat.addQuadCurve(to: CGPoint(x: x0, y: s.y), control: CGPoint(x: x0 + L / 2, y: s.y + H)); boat.closeSubpath()
    g.addPath(boat); g.setFillColor(RGB(0x8a4a32).cg); g.fillPath()
    g.rect(x0 + L / 2 - 4, s.y - 1.6, 8, 3.2, Ink.marigold)
    g.addPath(boat); g.setStrokeColor(Ink.ink.cg); g.setLineWidth(1.5); g.strokePath()
    g.restoreGState()
  }
  private func draw(_ g: CGContext, _ image: CGImage?, row: Int, _ dest: CGRect) {
    guard let image, let part = image.cropping(to: CGRect(x: 0, y: Double(row) * Cloth.unit, width: Double(image.width), height: Cloth.unit)) else { return }
    Weave.draw(g, part, dest)
  }
}

/// The page card: a real object that crashes in, bounces off the floor and walls, and can be thrown.
struct Card {
  var on = false
  var x = 0.0, y = 0.0, vx = 0.0, vy = 0.0, a = 0.0, w = 0.0, s = 1.0
  var hw = 190.0, hh = 118.0
  var inertia: Double { ((hw * 2) * (hw * 2) + (hh * 2) * (hh * 2)) / 12 }
  var rise = 0.0, grow = 0.0, life = 2.6, cool = 0.0
  var fall = false
  var pin: (lx: Double, ly: Double, x: Double, y: Double, t: Double)?
  var held: (lx: Double, ly: Double, x0: Double, y0: Double)?
  var page = Page.overview
}

@MainActor final class Play {
  static let shared = Play()
  static let floor = 716.0, wall = 216.0, right = 1200.0

  var t = 0.0
  private var last = 0.0
  var dt = 1.0 / 60
  var mouse = CGPoint(x: -99, y: -99)
  /// Where the pointer is anywhere in the window, and when it last moved. The cat watches it.
  var pointer = CGPoint(x: 600, y: 380), pointerAt = 0.0
  var drag = 0.0
  var still = false
  /// How the pages that free space are drawn.
  var look = Look(rawValue: UserDefaults.standard.string(forKey: "look") ?? "") ?? .bubbles
  var bits: [String: Bit] = [:]
  var lastList: [Bit] = []
  var pageAt = -9.0
  var page = Page.overview
  var loading: Set<Page> = []
  var cloths: [String: Cloth] = [:]
  var ball = 0.0, freed = 0.0
  /// How far each yarn ball on the Overview has turned.
  var spin = [Double](repeating: 0, count: 7)
  /// Where each yarn ball has rolled to. Empty until the Overview first draws.
  var yarnX: [Double] = []
  /// Threads from shuttles to yarn balls, drawn on their own thin layer.
  var threads: [(a: CGPoint, b: CGPoint, c: RGB, k: Double)] = []
  var card = Card()
  var cheer = 0.0
  var jolt = 0.0
  var row = Page.overview
  var heroY = 0.0
  var hop: (from: Double, to: Double, t0: Double)?
  var hops: [Double] = []
  var rowY: [Page: Double] = [:]
  var mapZoom: (from: CGRect?, t: Double)?
  var tick = 0

  struct Coin { var x0, y0, x1, y1, t, len, s: Double }
  struct Speck { var x, y, vx, vy, r, vr, s: Double; var c: RGB; var life: Double }
  struct Pop { var x, y: Double; let text, sub: String; let t0: Double }
  var coins: [Coin] = []
  var specks: [Speck] = []
  var pops: [Pop] = []
  var stamp: (text: String, t0: Double)?
  var shake: (a: Double, t0: Double)?
  var bumpAt = -9.0

  func bit(_ s: Spec) -> Bit {
    if let b = bits[s.id] { b.spec = s; return b }
    let b = Bit(s); bits[s.id] = b; return b
  }

  /// Moves everything on to now. Several views draw the same moment, so this runs once for it.
  func advance(_ now: Double) {
    if last == 0 || now - last > 0.25 { last = now - 1.0 / 60 }
    guard now > last + 0.001 else { return }
    dt = min(0.05, now - last); last = now; t += dt; tick += 1
    cheer = max(0, cheer - dt); jolt -= dt
    ball = mix(ball, freed, 0.06)
    drag *= 0.7
    stepCard(dt)
    stepEffects(dt)
    if var z = mapZoom { z.t += dt * 2.4; mapZoom = z.t >= 1 || still ? nil : z }
  }

  /// Moves one thing toward what it should show.
  func step(_ b: Bit, _ n: Int, hot: Bool, dim: Bool) {
    let e = still ? 1 : 1 - pow(0.87, dt * 60), s = b.spec
    let to = (a: s.sel && !s.ok ? 1.0 : 0, o: s.target, h: hot ? 1.0 : 0)
    b.a += (to.a - b.a) * e; b.o += (to.o - b.o) * e * 0.6; b.h += (to.h - b.h) * e
    b.al += ((dim ? 0.25 : 1) - b.al) * e
    if t - pageAt > Double(n) * 0.05 { b.grow += (1 - b.grow) * e * 0.7 }
    if still { b.grow = 1 }
    b.flip = min(1, b.flip + dt * 1.9)
    if b.gone && b.g < 1 { b.g = still ? 1 : min(1, b.g + dt / (0.5 + min(0.9, s.gb * 0.12))) }
    if b.tug > 0 { b.tug = max(0, b.tug - dt * 2); b.g = sin(b.tug * .pi) * 0.3; if b.tug == 0 { b.g = 0 } }
    if b.sew < 1 { b.sew = min(1, b.sew + dt * 2.4) }
    if s.sw && b.lastOn != s.on { b.flip = 0; b.lastOn = s.on }
  }

  // MARK: - Page card

  func showCard(_ p: Page) {
    guard !still else { return }
    let hw = 190.0, hh = 118.0, r = { Double.random(in: 0..<1) }
    var c = Card(on: true, hw: hw, hh: hh, page: p)
    switch p.crash {
    case "drop": (c.x, c.y, c.vx, c.vy, c.a, c.w) = (600 + r() * 200, -hh - 40, 0, 200, (r() - 0.5) * 0.08, 0)
    case "tilt": (c.x, c.y, c.vx, c.vy, c.a, c.w) = (760, -hh - 80, -150, 400, 0.7, -1.2)
    case "spin": (c.x, c.y, c.vx, c.vy, c.a, c.w) = (300, -hh, 1100, -300, -1, 7)
    case "launch": (c.x, c.y, c.vx, c.vy, c.a, c.w) = (560 + r() * 200, 760 + hh, (r() - 0.5) * 300, -2350, 0.2, (r() > 0.5 ? 1 : -1) * 5.5); c.rise = 0.7
    case "swingR": (c.x, c.y, c.vx, c.vy, c.a, c.w) = (980, -hh - 60, -900, 300, 0.5, 0); c.pin = (hw - 26, -hh + 12, 950, 26, 1.1)
    case "swing": (c.x, c.y, c.vx, c.vy, c.a, c.w) = (470, -hh - 60, 900, 300, -0.5, 0); c.pin = (-hw + 26, -hh + 12, 470, 26, 1.1)
    case "slam": (c.x, c.y, c.vx, c.vy, c.a, c.w) = (708, 330, 0, 0, -0.1, 1.6); c.grow = 0.26
    default: (c.x, c.y, c.vx, c.vy, c.a, c.w) = (1200 + hw + 80, 300, -2900, -260, 0.15, -1.2)
    }
    card = c
    Sound.blip(p.crash == "slide" ? 900 : 700, 0.22, 120, 0.02, square: false)
  }

  func grab(_ at: CGPoint) {
    guard card.on else { return }
    let dx = at.x - card.x, dy = at.y - card.y, co = cos(-card.a), si = sin(-card.a)
    card.held = (dx * co - dy * si, dx * si + dy * co, at.x, at.y); card.pin = nil; card.grow = 0; card.s = 1; card.fall = false
    Sound.blip(500, 0.04)
  }
  func letGo(_ at: CGPoint) {
    guard let h = card.held else { return }
    card.held = nil
    if hypot(at.x - h.x0, at.y - h.y0) < 6 {
      let side: Double = card.x > 700 ? 1 : -1
      card.vy = -1500; card.vx = side * 600; card.w = side * 7; card.fall = true
      Sound.blip(300, 0.25, 1200, 0.025, square: false)
    } else { card.life = 1.8 }
  }

  private func stepCard(_ dt: Double) {
    guard card.on else { return }
    var c = card
    defer { card = c }
    if c.grow > 0 {
      c.grow -= dt; c.s = 1 + max(0, c.grow) / 0.26 * 1.4
      if c.grow <= 0 { c.s = 1; doShake(1.4); Sound.blip(80, 0.18, 50, 0.08); dust(c.x, c.y + c.hh, 24) }
      return
    }
    if c.held == nil && !c.fall { c.life -= dt; if c.life <= 0 { c.fall = true; Sound.blip(500, 0.3, 80, 0.02, square: false) } }
    c.cool -= dt
    let n = 5, h = dt / Double(n), I = c.inertia
    func force(_ lx: Double, _ ly: Double, _ tx: Double, _ ty: Double, _ K: Double, _ Cd: Double) {
      let co = cos(c.a), si = sin(c.a), rx = lx * co - ly * si, ry = lx * si + ly * co, px = c.x + rx, py = c.y + ry
      let vx = c.vx - c.w * ry, vy = c.vy + c.w * rx, fx = K * (tx - px) - Cd * vx, fy = K * (ty - py) - Cd * vy
      c.vx += fx * h; c.vy += fy * h; c.w += (rx * fy - ry * fx) * h / I
    }
    for _ in 0..<n {
      c.vy += 2600 * h
      if c.rise > 0 { c.rise -= h }
      if c.held == nil && c.pin == nil && c.rise <= 0 && !c.fall && c.vy > -200 {
        let d = atan2(sin(c.a), cos(c.a))
        if abs(d) > 0.6 { c.w -= (d > 0 ? 1 : -1) * 70 * h; c.w *= 0.985 }
      }
      if let p = c.pin {
        force(p.lx, p.ly, p.x, p.y, 260, 3)
        c.pin?.t -= h
        if (c.pin?.t ?? 0) <= 0 { c.pin = nil; Sound.blip(1400, 0.05, 1800, 0.03) }
      }
      if let held = c.held { force(held.lx, held.ly, mouse.x, mouse.y, 520, 26) }
      c.w *= 0.9985; c.x += c.vx * h; c.y += c.vy * h; c.a += c.w * h
      let co = cos(c.a), si = sin(c.a)
      for (lx, ly) in [(-c.hw, -c.hh), (c.hw, -c.hh), (c.hw, c.hh), (-c.hw, c.hh)] {
        let rx = lx * co - ly * si, ry = lx * si + ly * co, px = c.x + rx, py = c.y + ry
        for (nx, ny, pen) in [(0.0, -1.0, c.fall || c.rise > 0 ? -1 : py - Play.floor), (1, 0, Play.wall - px), (-1, 0, px - Play.right)] {
          guard pen > 0 else { continue }
          let vx = c.vx - c.w * ry, vy = c.vy + c.w * rx, vn = vx * nx + vy * ny
          c.x += nx * pen * 0.9; c.y += ny * pen * 0.9
          guard vn < 0 else { continue }
          let rn = rx * ny - ry * nx, e = vn < -120 ? 0.32 : 0, j = -(1 + e) * vn / (1 + rn * rn / I)
          c.vx += j * nx; c.vy += j * ny; c.w += rn * j / I
          let tx = -ny, ty = nx, vt = vx * tx + vy * ty, rt = rx * ty - ry * tx, jt = cl(-vt / (1 + rt * rt / I), -0.5 * j, 0.5 * j)
          c.vx += jt * tx; c.vy += jt * ty; c.w += rt * jt / I
          if vn < -420 && c.cool <= 0 { c.cool = 0.15; doShake(min(1.6, -vn / 1400)); Sound.blip(110, 0.14, 60, 0.06); dust(px, py, min(22, Int(-vn / 60))); jolt = 0.35 }
        }
      }
    }
    if (c.y - 300 > 760 && c.rise <= 0) || c.x < -500 || c.x > 1700 { c.on = false }
  }

  // MARK: - Effects

  func doShake(_ n: Double = 1) { if !still { shake = (9 * n, t) } }
  var shakeOffset: CGSize {
    guard let s = shake else { return .zero }
    let u = (t - s.t0) / 0.24
    if u >= 1 { shake = nil; return .zero }
    let keys: [(Double, Double)] = [(0, 0), (1, 0.4), (-0.7, -0.3), (0.4, 0.2), (0, 0)], q = u * 4, i = min(3, Int(q)), f = q - Double(i)
    return CGSize(width: s.a * mix(keys[i].0, keys[i + 1].0, f), height: s.a * mix(keys[i].1, keys[i + 1].1, f))
  }
  func dust(_ x: Double, _ y: Double, _ n: Int = 14) {
    let c = [Ink.paper2, Ink.desk, Ink.marigold, Ink.paper3]
    for k in 0..<n { specks.append(Speck(x: x + (Double.random(in: 0..<1) - 0.5) * 30, y: y, vx: (Double.random(in: 0..<1) - 0.5) * 9, vy: -1 - Double.random(in: 0..<5), r: Double.random(in: 0..<tau), vr: (Double.random(in: 0..<1) - 0.5) * 0.4, s: 3 + Double.random(in: 0..<4), c: c[k % 4], life: 0.7)) }
  }
  func confetti(_ x: Double, _ y: Double) {
    guard !still else { return }
    let c = [Ink.marigold, Ink.cobalt, Ink.forest, Ink.teal, Ink.purple, Ink.go, Ink.paper3]
    for k in 0..<90 {
      let a = Double.random(in: 0..<tau), sp = 4 + Double.random(in: 0..<9)
      specks.append(Speck(x: x, y: y, vx: cos(a) * sp, vy: sin(a) * sp - 6, r: Double.random(in: 0..<tau), vr: (Double.random(in: 0..<1) - 0.5) * 0.5, s: 5 + Double.random(in: 0..<6), c: c[k % c.count], life: 1))
    }
  }
  func coins(_ x: Double, _ y: Double, _ gb: Double) {
    guard !still else { return }
    for k in 0..<min(14, 3 + Int((gb * 1.6).rounded())) {
      coins.append(Coin(x0: x + (Double.random(in: 0..<1) - 0.5) * 40, y0: y + (Double.random(in: 0..<1) - 0.5) * 30, x1: 30 + Double.random(in: 0..<150), y1: 726, t: -Double(k) * 0.05, len: 0.75 + Double.random(in: 0..<0.25), s: 7 + Double.random(in: 0..<3)))
    }
  }
  func pop(_ text: String, _ x: Double, _ y: Double, _ sub: String = "") { pops.append(Pop(x: x, y: y - 40, text: text, sub: sub, t0: t)) }

  private func stepEffects(_ dt: Double) {
    var k = coins.count - 1
    while k >= 0 {
      coins[k].t += dt / coins[k].len
      if coins[k].t >= 1 { coins.remove(at: k); Sound.blip(1200 + Double.random(in: 0..<400), 0.035, 1800, 0.012); bumpAt = t }
      k -= 1
    }
    k = specks.count - 1
    while k >= 0 {
      var b = specks[k]
      b.vy += 0.35; b.vx *= 0.985; b.x += b.vx; b.y += b.vy; b.r += b.vr; b.life -= dt * 0.45
      if b.life <= 0 || b.y > 800 { specks.remove(at: k) } else { specks[k] = b }
      k -= 1
    }
    pops.removeAll { t - $0.t0 > 1.2 }
    if let s = stamp, t - s.t0 > 1.5 { stamp = nil }
  }

  /// Coins, confetti and dust over the whole window.
  func drawEffects(_ g: CGContext) {
    for c in coins where c.t >= 0 {
      let u = c.t * c.t * (3 - 2 * c.t)
      Weave.token(g, mix(c.x0, c.x1, u), mix(c.y0, c.y1, u) - sin(u * .pi) * 170, c.s, c.t * 14)
    }
    for b in specks {
      g.saveGState(); g.setAlpha(min(1, b.life * 3)); g.translateBy(x: b.x, y: b.y); g.rotate(by: b.r); g.scaleBy(x: cos(b.r * 3), y: 1)
      Weave.diamond(g, 0, 0, b.s + 1.5, Ink.ink); Weave.diamond(g, 0, 0, b.s, b.c); g.restoreGState()
    }
  }
  var busy: Bool { card.on || !coins.isEmpty || !specks.isEmpty || !pops.isEmpty || stamp != nil || shake != nil || hop != nil || cheer > 0 }
}
