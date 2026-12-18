import AppKit
import EndodCore
import SwiftUI

/// One drawing for each page. Each reads the same few numbers of a thing, so the picture always shows what is true.
/// Pages are drawn in their own space, 556 by 588 at (600, 78), and scaled into the stage.
@MainActor enum Scenes {
  static let X = 600.0, Y = 78.0, W = 556.0, H = 588.0
  static let SX = 0.94, OX = (560 - 556 * 0.94) / 2, OY = 120.0
  static let OVX = 246.0, OVW = 62.0, OVG = 73.0, OVY = 162.0
  /// The pages that hang as cloths on the Overview, left to right.
  static let hang: [Page] = [.guardian, .startup, .apps, .files, .ai, .caches, .projects]

  /// From window space (already moved left by the sidebar) into page space.
  static func pageSpace(_ g: CGContext) { g.translateBy(x: OX + 216, y: OY); g.scaleBy(x: SX, y: SX); g.translateBy(x: -X, y: -Y) }

  /// From page space to the window.
  static func toWin(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: (x - X) * SX + OX + 216, y: (y - Y) * SX + OY) }
  static func toScene(_ p: CGPoint) -> CGPoint { CGPoint(x: (p.x - 216 - OX) / SX + X, y: (p.y - OY) / SX + Y) }

  // MARK: - What each page shows

  static func spec(_ m: Model, _ i: Item) -> Spec {
    Spec(id: i.id, name: i.name, sub: i.section == .projects ? i.tag : i.detail.isEmpty ? i.tag : i.detail, gb: Double(m.chosen(i).bytes) / 1e9, sel: m.selected.contains(i.id) && i.selectable,
         lock: !i.selectable, group: i.group, age: i.months, parts: i.pieces.dropFirst().map { m.chosen(i).paths.contains($0.path) }, act: .item(i.id))
  }

  static func specs(_ m: Model, _ p: Page) -> [Spec] {
    switch p {
    case .overview: return []
    case .caches: return Array(m.cacheList.prefix(14).map { spec(m, $0) })
    case .projects: return Array(m.projects.prefix(9).map { spec(m, $0) })
    case .files: return Array(m.fileList.prefix(12).map { spec(m, $0) })
    case .apps: return Array(m.appList.prefix(7).map { spec(m, $0) })
    case .map:
      let (dirs, items) = m.map()
      let all = dirs.map { Spec(id: "dir:" + $0.path, name: $0.name, sub: "Folder", gb: Double($0.bytes) / 1e9, group: "dir", act: .dir($0.path)) } + items.map { spec(m, $0) }
      return Array(all.filter { $0.gb > 0 }.sorted { $0.gb > $1.gb }.prefix(24))
    case .ai:
      let models = m.models.map { s in Spec(id: "model:" + s.id, name: s.model.name, sub: s.bytes.map { size($0) } ?? "Size hidden", gb: Double(s.bytes ?? 0) / 1e9, sel: m.unusedModels.contains { $0.id == s.id }, act: .model(s.id)) }
      let features = Intelligence.features.map { f in Spec(id: "ai:" + f.id, name: f.name, sub: f.detail, on: !m.aiDraft.contains(f.id), sw: true, act: .ai(f.id)) }
      return models + features
    case .startup:
      return m.groups.prefix(10).map { g in
        let when = g.jobs.map(\.when).joined(separator: " ").lowercased()
        let busy = when.contains("always") || when.contains("running") ? 1 : when.contains("hour") || when.contains("minute") ? 0.55 : when.contains("login") ? 0.3 : 0.16
        return Spec(id: "group:" + g.id, name: g.name, sub: plural(g.jobs.count, "item"), on: g.enabled, sw: true, busy: busy, act: .startup(g.id))
      }
    case .guardian: return m.checks.map { c in Spec(id: "check:" + c.id, name: c.name, sub: c.label, sel: c.good == false, ok: c.good != false, act: .check(c.id)) }
    case .tweaks: return Tweaks.all.filter { $0.group == m.tweakGroup }.map { t in Spec(id: "tweak:" + t.id, name: t.name, sub: t.detail, on: m.isOn(t), sw: true, act: .tweak(t.id)) }
    case .autopilot: return Autopilot.Job.allCases.map { j in Spec(id: "job:" + j.rawValue, name: j.name, sub: j.detail, on: m.jobsOn.contains(j), sw: true, act: .job(j)) }
    case .history: return m.entries.prefix(6).map { e in Spec(id: "entry:" + e.id, name: e.title, sub: e.date.formatted(.relative(presentation: .named)), gb: Double(e.bytes) / 1e9, on: e.undone, fixed: !e.canUndo && !e.undone, act: .entry(e.id)) }
    }
  }

  /// The things on each cloth of the Overview.
  static func cloths(_ m: Model) -> [Page: [Spec]] {
    var out: [Page: [Spec]] = [:]
    func top(_ s: EndodCore.Section, _ f: (Item) -> Bool = { _ in true }) -> [Spec] { Array(m.items(s).filter { $0.selectable && f($0) }.sorted { $0.bytes > $1.bytes }.prefix(7).map { spec(m, $0) }) }
    out[.caches] = top(.caches); out[.projects] = top(.projects); out[.files] = top(.files); out[.apps] = top(.apps) { $0.group == "installed" }
    out[.ai] = Array(specs(m, .ai).filter(\.sw).prefix(7))
    out[.startup] = Array(specs(m, .startup).prefix(7))
    out[.guardian] = specs(m, .guardian)
    return out
  }

  // MARK: - Drawing

  /// Draws one line of text, cut short with "…" past `width`. `y` is a little below the baseline, as before.
  /// With `halo`, a thin outline in that colour goes under the letters so they read on any background.
  /// Lines are laid out once and kept, so drawing the same words every frame costs almost nothing.
  static func text(_ g: CGContext, _ s: String, _ x: Double, _ y: Double, size: Double, weight: NSFont.Weight = .heavy, mono: Bool = false, color: RGB, center: Bool = true, width: Double = 400, halo: RGB? = nil) {
    guard !s.isEmpty, let set = lineSet(s, size, weight, mono, color, width, halo) else { return }
    let x0 = center ? x - set.width / 2 : x, base = y - size * 0.95 + set.ascent
    g.saveGState()
    g.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
    g.setLineJoin(.round)
    // The outline is the word filled in the halo colour, a step away in eight directions: filled letters are cached by macOS.
    if let h = set.halo {
      let d = 1.3
      for (dx, dy) in [(d, 0.0), (-d, 0), (0, d), (0, -d), (d * 0.7, d * 0.7), (-d * 0.7, d * 0.7), (d * 0.7, -d * 0.7), (-d * 0.7, -d * 0.7)] {
        g.textPosition = CGPoint(x: x0 + dx, y: base + dy); CTLineDraw(h, g)
      }
    }
    g.textPosition = CGPoint(x: x0, y: base); CTLineDraw(set.line, g)
    g.restoreGState()
  }

  private struct LineSet { let line: CTLine; let halo: CTLine?; let width: Double; let ascent: Double }
  private static var lineSets: [String: LineSet] = [:]
  private static func lineSet(_ s: String, _ size: Double, _ weight: NSFont.Weight, _ mono: Bool, _ color: RGB, _ width: Double, _ halo: RGB?) -> LineSet? {
    // Colours in small steps, so a colour that's changing makes only a few entries.
    func q(_ c: RGB) -> String { "\(Int(c.r * 40)),\(Int(c.g * 40)),\(Int(c.b * 40))" }
    let key = "\(s)|\(size)|\(weight.rawValue)|\(mono)|\(q(color))|\(halo.map(q) ?? "")|\(Int(width))"
    if let hit = lineSets[key] { return hit }
    if lineSets.count > 800 { lineSets.removeAll() }
    let font = mono ? NSFont.monospacedSystemFont(ofSize: size, weight: weight) : NSFont.systemFont(ofSize: size, weight: weight)
    func make(_ attrs: [NSAttributedString.Key: Any]) -> CTLine {
      var line = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: attrs))
      if CTLineGetTypographicBounds(line, nil, nil, nil) > width {
        let dots = CTLineCreateWithAttributedString(NSAttributedString(string: "…", attributes: attrs))
        line = CTLineCreateTruncatedLine(line, width, .end, dots) ?? line
      }
      return line
    }
    let ink = NSColor(srgbRed: color.r, green: color.g, blue: color.b, alpha: 1)
    let line = make([.font: font, .foregroundColor: ink])
    let outline = halo.map { h in
      make([.font: font, .foregroundColor: NSColor(srgbRed: h.r, green: h.g, blue: h.b, alpha: 1)])
    }
    let set = LineSet(line: line, halo: outline, width: CTLineGetTypographicBounds(line, nil, nil, nil), ascent: font.ascender)
    lineSets[key] = set
    return set
  }

  private static func easeBack(_ u: Double) -> Double { 1 + 2.4 * pow(u - 1, 3) + 1.4 * pow(u - 1, 2) }
  private static func wobble(_ u: Double) -> Double { u >= 1 ? 1 : 1 - cos(u * .pi * 4.5) * exp(-u * 6) }
  private static func bounce(_ x: Double) -> Double {
    let n = 7.5625, d = 2.75
    var u = x
    if u < 1 / d { return n * u * u }
    if u < 2 / d { u -= 1.5 / d; return n * u * u + 0.75 }
    if u < 2.5 / d { u -= 2.25 / d; return n * u * u + 0.9375 }
    u -= 2.625 / d; return n * u * u + 0.984375
  }
  /// How the picture of each page arrives. Window coordinates.
  private static func enter(_ g: CGContext, _ p: Page, _ u: Double) {
    func about(_ x: Double, _ y: Double, _ f: () -> Void) { g.translateBy(x: x, y: y); f(); g.translateBy(x: -x, y: -y) }
    switch p {
    case .overview: g.translateBy(x: 0, y: -720 * (1 - bounce(u)))
    case .caches: break
    case .projects: about(496, 650) { let k = max(0.01, easeBack(u)); g.scaleBy(x: k, y: k) }
    case .files: about(496, 400) { let k = easeBack(u); g.rotate(by: -1.1 * (1 - k)); g.scaleBy(x: max(0.01, k), y: max(0.01, k)) }
    case .map: g.setAlpha(cl(u * 2)); about(496, 400) { let k = mix(2.4, 1, 1 - pow(1 - u, 4)); g.scaleBy(x: k, y: k) }
    case .apps: about(496, 400) { let k = 1 - pow(1 - u, 3); g.rotate(by: tau * (1 - k)); g.scaleBy(x: max(0.01, k), y: max(0.01, k)) }
    case .ai: about(496, 118) { g.scaleBy(x: 1, y: max(0.01, wobble(u))) }
    case .startup: about(496, 400) { g.scaleBy(x: max(0.01, wobble(u)), y: 1) }
    case .guardian: about(496, -40) { g.rotate(by: 0.9 * cos(u * 11) * pow(1 - u, 2)); g.translateBy(x: 0, y: -500 * pow(1 - min(1, u * 3), 2)) }
    case .tweaks: about(496, 400) { g.scaleBy(x: max(0.02, abs(cos((1 - pow(1 - u, 2)) * tau))), y: 1) }
    case .autopilot: g.translateBy(x: 0, y: 720 * (1 - bounce(u)))
    case .history: about(496, 118) { g.translateBy(x: 0, y: -560 * pow(1 - min(1, u * 2.2), 2)); g.scaleBy(x: 1, y: max(0.01, wobble(u))) }
    }
  }

  /// Draws the whole stage. `g` is in stage coordinates, 560 by 716.
  static func draw(_ g: CGContext, page: Page, list: [Bit], cloths: [Page: [Bit]], d: Dress, play: Play, hot: String?, busy: Bool) {
    let t = play.still ? 0 : play.t
    g.translateBy(x: -216, y: 0)
    g.setLineJoin(.round); g.setLineCap(.butt)
    g.saveGState()
    Looks.labels = []
    if page == .overview { overview(g, cloths, play, d, t) } else if Looks.on(page) {
      g.saveGState(); pageSpace(g); Looks.draw(g, page, list, play, d, t); g.restoreGState()
    } else {
      g.saveGState(); g.translateBy(x: OX + 216, y: OY); g.scaleBy(x: SX, y: SX); g.translateBy(x: -X, y: -Y)
      switch page {
      case .caches: caches(g, list, play, d, t)
      case .map: map(g, list, play, d, t)
      case .projects: projects(g, d, t, list)
      case .files: files(g, d, t, list)
      case .apps: apps(g, d, t, list)
      case .ai: ai(g, d, t, list)
      case .startup: startup(g, d, t, list, play.dt)
      case .guardian: security(g, d, t, list)
      case .tweaks: tweaks(g, d, t, list)
      case .autopilot: autopilot(g, d, list, play.dt)
      case .history: history(g, d, t, list)
      default: break
      }
      g.restoreGState()
    }
    g.restoreGState()
    // Thread texture and a soft light from the top left, over everything drawn.
    g.saveGState(); g.setBlendMode(.sourceAtop)
    let area = CGRect(x: 216, y: 0, width: 560, height: 716)
    g.draw(Weave.twill, in: CGRect(x: 216, y: 0, width: 6, height: 6), byTiling: true)
    let colors = [CGColor(srgbRed: 1, green: 250 / 255, blue: 235 / 255, alpha: 0.14), CGColor(srgbRed: 40 / 255, green: 20 / 255, blue: 10 / 255, alpha: 0.12)] as CFArray
    if let lg = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors, locations: [0, 1]) { g.clip(to: area); g.drawLinearGradient(lg, start: CGPoint(x: 216, y: 0), end: CGPoint(x: 776, y: 716), options: []) }
    g.restoreGState()
  }

  /// A ball of tomato thread: everything cleaned is wound onto it.
  static func ball(_ g: CGContext, _ x: Double, _ y: Double, _ th: CGPoint?, _ play: Play) {
    let b = play.ball, r = b > 0.05 || th != nil ? 11 + sqrt(b) * 3.4 : 0
    if let th {
      g.stroke(Ink.go, 2.6); g.beginPath(); g.move(to: th)
      g.addCurve(to: CGPoint(x: x, y: y - r), control1: CGPoint(x: th.x + 40, y: th.y + 30), control2: CGPoint(x: (th.x + x) / 2, y: max(th.y, y) - 40 + sin(play.t * 9) * 14)); g.strokePath()
    }
    guard r > 0 else { return }
    yarn(g, x, y, r, Ink.go, th != nil ? play.t * 7 : b * 0.3)
    if b > 0.1 { text(g, String(format: "%.1f GB", b), x + r + 12, y + 7, size: 20, color: Ink.ink, center: false) }
  }

  /// A ball of yarn, wound criss-cross: two crossing layers of strands over a few turns round the middle.
  static func yarn(_ g: CGContext, _ x: Double, _ y: Double, _ r: Double, _ c: RGB, _ turn: Double) {
    g.saveGState()
    g.dot(x + 3, y + 3, r, Ink.ink)
    g.translateBy(x: x, y: y)
    g.dot(0, 0, r, c)
    g.addEllipse(in: CGRect(x: -r, y: -r, width: r * 2, height: r * 2)); g.clip()
    let dark = c.mix(Ink.ink, 0.45), light = c.mix(RGB(0xfff6dc), 0.5), gap = max(3.2, r / 4.2)
    g.setLineWidth(max(1.1, r / 11)); g.setLineCap(.round)
    // Each layer is a set of parallel strands bent round the ball, so it reads as round, not flat.
    for (k, angle) in [0.75, -0.75, 0.0].enumerated() {
      g.saveGState(); g.rotate(by: angle + turn * (k == 2 ? 0.6 : 1))
      var a = -r - gap + (turn * 3).truncatingRemainder(dividingBy: gap)
      while a < r + gap {
        let bend = sqrt(max(0, 1 - (a / r) * (a / r))) * r * 0.42
        g.setStrokeColor((k == 1 ? light : dark).cg)
        g.move(to: CGPoint(x: a, y: -r * 1.05)); g.addQuadCurve(to: CGPoint(x: a, y: r * 1.05), control: CGPoint(x: a + bend, y: 0)); g.strokePath()
        a += gap * (k == 2 ? 2.2 : 1)
      }
      g.restoreGState()
    }
    // Shade the lower side, light the upper one.
    g.setFillColor(red: 0.17, green: 0.12, blue: 0.11, alpha: 0.18); g.fillEllipse(in: CGRect(x: -r * 0.6, y: -r * 0.25, width: r * 1.9, height: r * 1.6))
    g.setFillColor(red: 1, green: 1, blue: 1, alpha: 0.28); g.fillEllipse(in: CGRect(x: -r * 0.62, y: -r * 0.7, width: r * 0.6, height: r * 0.42))
    g.resetClip()
    g.setStrokeColor(Ink.ink.cg); g.setLineWidth(2); g.strokeEllipse(in: CGRect(x: -r, y: -r, width: r * 2, height: r * 2))
    g.restoreGState()
  }

  /// Yarn balls on the Overview mat, one colour each. A cloth being woven pulls its thread from one.
  static let yarns: [(x: Double, y: Double, r: Double, c: RGB)] = {
    let colors = [Ink.cobalt, Ink.marigold, Ink.forest, Ink.teal, Ink.purple, Ink.gold, Ink.cobalt]
    return colors.enumerated().map { k, c in
      // One ball under each cloth; the middle one steps aside for the tomato ball.
      let x = OVX + Double(k) * OVG + OVW / 2 + (k == 3 ? 30 : 0)
      return (x, k % 2 == 0 ? 666 : 676, k == 3 ? 9 : k % 2 == 0 ? 13.5 : 11, c)
    }
  }()

  // MARK: Overview and Caches

  private static func overview(_ g: CGContext, _ cloths: [Page: [Bit]], _ play: Play, _ d: Dress, _ t: Double) {
    Weave.ground(g, 496, 682, 236, 17)
    g.rect(232, 150, 10, 534, RGB(0x8a4a32)); g.rect(750, 150, 10, 534, RGB(0x8a4a32))
    var most = 1
    for p in hang { if let c = play.cloths[p.rawValue] { most = max(most, c.rows.count) } }
    let oc = min(5.4, 470 / Double(most))
    var th: CGPoint?
    for (k, p) in hang.enumerated() {
      let cloth = play.cloths[p.rawValue] ?? Cloth(p.rawValue)
      play.cloths[p.rawValue] = cloth
      cloth.set(cloths[p] ?? [], dress: p.dress, sizes: p != .guardian && p != .startup && p != .ai)
      cloth.x = OVX + Double(k) * OVG
      if let x = cloth.hang(g, x: cloth.x, w: OVW, c: oc, t: t, y0: OVY, k: Double(k), still: play.still, knits: true, loading: play.loading.contains(p), go: Ink.go) { th = x }
    }
    g.round(CGRect(x: 222, y: 152, width: 548, height: 11), 5, RGB(0x5e3122))
    Weave.diamond(g, 237, 157, 10, Ink.marigold); Weave.diamond(g, 755, 157, 10, Ink.marigold)
    // Threads from the shuttles down to their yarn balls; a ball turns while it feeds.
    // While its cloth is being woven, a ball rolls about the floor feeding thread; then it rolls home.
    if play.yarnX.count != yarns.count { play.yarnX = yarns.map(\.x) }
    play.threads = []
    for (k, p) in hang.enumerated() {
      let b = yarns[k], shuttle = play.t - play.pageAt > 0.95 ? play.cloths[p.rawValue]?.shuttleAt : nil
      let roam = b.x + sin(t * 0.55 + Double(k) * 1.9) * 120 + sin(t * 1.3 + Double(k)) * 34
      let want = shuttle != nil && !play.still ? min(736 - b.r, max(256 + b.r, roam)) : b.x
      let x = play.yarnX[k], nx = play.still ? want : mix(x, want, 0.045)
      play.spin[k] += (nx - x) / b.r
      play.yarnX[k] = nx
      if let s = shuttle { play.threads.append((s, CGPoint(x: nx, y: b.y - b.r), b.c, Double(k))) }
    }
    for (k, b) in yarns.enumerated() { yarn(g, play.yarnX[k], b.y, b.r, b.c, play.spin[k]) }
    ball(g, 496, 664, th, play)
  }

  private static func caches(_ g: CGContext, _ list: [Bit], _ play: Play, _ d: Dress, _ t: Double) {
    let cloth = play.cloths["caches page"] ?? Cloth("caches")
    play.cloths["caches page"] = cloth
    cloth.set(list.filter { !$0.gone || $0.g < 1 }, dress: d, sizes: true)
    let vis = Double(cloth.rows.filter { $0.bit.map { $0.g < 1 } ?? true }.count)
    cloth.c = mix(cloth.c, min(11, 520 / max(1, vis)), play.still ? 1 : 0.08)
    let drop = 0.0
    let th = cloth.hang(g, x: X, w: W, c: cloth.c, t: t, y0: 74 + drop, still: play.still, go: Ink.go)
    g.round(CGRect(x: X - 16, y: 66 + drop, width: W + 32, height: 11), 5, RGB(0x5e3122))
    if th != nil || play.ball > 0.05 { ball(g, X + W - 70, Y + H - 30, th, play) }
  }

  // MARK: Disk map

  struct Square { let bit: Bit; let r: CGRect }
  /// `least` is the smallest share of the area any one square gets, so a tiny thing next to a huge one still has room for its words.
  static func squares(_ list: [Bit], _ area: CGRect, least: Double = 0) -> [Square] {
    var out: [Square] = []
    let all = list.reduce(0) { $0 + max(0.0001, $1.spec.gb) }
    let floor = min(least, 1 / Double(max(1, list.count))) * all
    func size(_ b: Bit) -> Double { max(0.0001, b.spec.gb, floor) }
    func go(_ l: ArraySlice<Bit>, _ r: CGRect) {
      guard !l.isEmpty else { return }
      if l.count == 1 { out.append(Square(bit: l.first!, r: r)); return }
      let tot = l.reduce(0) { $0 + size($1) }
      var a = 0.0, n = l.startIndex
      while n < l.endIndex - 1 && (a + size(l[n]) / 2 < tot / 2 || n == l.startIndex) { a += size(l[n]); n += 1 }
      let k = a / tot
      if r.width > r.height {
        go(l[l.startIndex..<n], CGRect(x: r.minX, y: r.minY, width: r.width * k, height: r.height)); go(l[n...], CGRect(x: r.minX + r.width * k, y: r.minY, width: r.width * (1 - k), height: r.height))
      } else {
        go(l[l.startIndex..<n], CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height * k)); go(l[n...], CGRect(x: r.minX, y: r.minY + r.height * k, width: r.width, height: r.height * (1 - k)))
      }
    }
    go(ArraySlice(list), area)
    return out
  }
  private static func patch(_ g: CGContext, _ d: Dress, _ p: Square, _ n: Int) {
    let i = p.bit, e = i.h * 2, r = CGRect(x: p.r.minX + 3 - e, y: p.r.minY + 3 - e, width: max(1, p.r.width - 6 + e * 2), height: max(1, p.r.height - 6 + e * 2))
    let main = i.spec.lock ? RGB(0xb7a780) : d.stay[n % d.stay.count], other = i.spec.lock ? RGB(0xcdbf98) : d.stay[(n + 2) % d.stay.count], goes = i.a > 0.5
    g.saveGState(); g.setAlpha(i.al); g.clip(to: r)
    let base = p.r.insetBy(dx: 3, dy: 3), k = max(1, Int((base.height / 62).rounded())), bh = base.height / Double(k)
    for row in 0..<k {
      if let img = Weave.bandImage(w: base.width, h: bh, k: n + row * 2, col: row % 2 == 1 ? other : main, goes: goes) {
        Weave.draw(g, img, CGRect(x: r.minX, y: r.minY + Double(row) * r.height / Double(k), width: r.width, height: r.height / Double(k)))
      }
    }
    g.restoreGState()
    g.saveGState(); g.setAlpha(i.al); g.stroke(d.pin, 3); g.stroke(r)
    if r.width > 66 && r.height > 44 {
      let tw = min(r.width - 16, max(Double(i.spec.name.count) * 7.6, 44) + 22)
      let box = CGRect(x: r.midX - tw / 2, y: r.midY - 21, width: tw, height: 42)
      g.rect(box.minX, box.minY, box.width, box.height, goes ? d.go : Ink.ink); g.stroke(Ink.ink, 3); g.stroke(box)
      text(g, i.spec.name, r.midX, r.midY - 3, size: 13, weight: .heavy, color: goes ? Ink.ink : Ink.paper3, width: tw - 12)
      text(g, size(Int64(i.spec.gb * 1e9)), r.midX, r.midY + 13, size: 12, weight: .medium, mono: true, color: goes ? Ink.ink : Ink.paper3, width: tw - 8)
    }
    g.restoreGState()
    i.px = r.midX; i.py = r.midY; i.box = p.r; i.hitR = 0
  }
  private static func map(_ g: CGContext, _ list: [Bit], _ play: Play, _ d: Dress, _ t: Double) {
    let area = CGRect(x: X, y: Y, width: W, height: H), sq = squares(list.filter { $0.g < 1 }, area)
    if let z = play.mapZoom, let from = z.from {
      // Zooms out of the patch that was opened.
      let k = 1 - pow(1 - z.t, 3)
      g.saveGState(); g.clip(to: area)
      g.translateBy(x: mix(from.minX, X, k), y: mix(from.minY, Y, k)); g.scaleBy(x: mix(from.width / W, 1, k), y: mix(from.height / H, 1, k)); g.translateBy(x: -X, y: -Y)
      for (n, p) in sq.enumerated() { patch(g, d, p, n) }
      g.restoreGState()
      return
    }
    for (n, p) in sq.enumerated() {
      let e = p.bit.grow * (1 - p.bit.g)
      if e > 0.98 { patch(g, d, p, n) } else {
        g.saveGState(); g.translateBy(x: p.r.midX, y: p.r.midY); g.scaleBy(x: max(0.01, e), y: max(0.01, e)); g.translateBy(x: -p.r.midX, y: -p.r.midY)
        patch(g, d, p, n); g.restoreGState()
      }
    }
  }

  // MARK: Pages with pictures

  private static func tone(_ d: Dress, _ i: Bit, _ k: Int) -> RGB { d.stay[k % d.stay.count].mix(d.go, i.a) }
  private static func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

  /// Branches from the mesob. One branch is one project, its leaves are its packages. Cleaning blows the leaves away.
  private static func projects(_ g: CGContext, _ d: Dress, _ t: Double, _ L: [Bit]) {
    let bx = X + W / 2, by = Y + H - 112, most = max(0.001, L.map(\.spec.gb).max() ?? 1)
    Weave.ground(g, bx, Y + H - 4, 190, 17)
    let order = L.sorted { $0.spec.gb > $1.spec.gb }, slot = [0, 1, -1, 2, -2, 3, -3, 4, -4]
    g.setLineCap(.round)
    for (n, i) in order.enumerated() {
      let nd = Double(n), rel = sqrt(i.spec.gb / most)
      let ang = Double(slot[n % slot.count]) * 0.265 * (1 + 0.02 * sin(t * 0.7 + nd))
      let len = min((190 + 250 * rel) * (0.96 + 0.04 * i.al) * i.grow, 240 / max(0.01, abs(sin(ang))))
      let wind = sin(t * 0.9 + nd * 1.3) * 7 + i.h * 5, bend = sin(ang) * 60
      func at(_ u: Double) -> CGPoint { let s = u * len, w = wind * u * u; return pt(bx + sin(ang) * s * 1.02 + bend * u * u + w, by - cos(ang * 0.86) * s + abs(ang) * 34 * u * u) }
      g.setAlpha(i.al * (1 - cl((i.g - 0.75) * 4))); g.stroke(RGB(0x6b3a24), 3 + i.h)
      g.line([pt(bx, by)] + stride(from: 0.1, through: 1.001, by: 0.1).map(at))
      let pairs = Int((6 + rel * 13).rounded()), old = cl(Double(i.spec.age) / 14), lc = (old > 0.5 ? RGB(0xc99a2e) : RGB(0x4f8a3e)).mix(d.go, i.a * 0.95)
      for q in 0..<pairs {
        for side in [-1.0, 1.0] {
          let u = 0.3 + 0.66 * Double(q) / Double(pairs), p = at(u), id = Double(q * 2 + (side > 0 ? 1 : 0) + n * 40), size = (23 - 8 * u) * (0.8 + 0.2 * rel * 1.3)
          if old > 0.4 && rnd(id) < old * 0.35 { continue } // Old projects have lost some leaves.
          let f = cl(i.g * 2.2 - rnd(id) * 0.9 - (1 - u) * 0.3), fx = f * f * (260 + 240 * rnd(id + 1)), fy = -f * 70 * rnd(id + 2) + f * f * 120 * rnd(id + 3)
          let a = ang + side * (0.85 + 0.25 * old) + sin(t * 1.4 + id) * 0.05 + f * 9 * (rnd(id) - 0.3)
          g.saveGState(); g.translateBy(x: p.x + fx, y: p.y + fy + sin(f * 12 + id) * 10 * f); g.rotate(by: a); g.setAlpha(i.al * (1 - f * f))
          g.fill(lc); g.beginPath(); g.move(to: .zero)
          g.addQuadCurve(to: pt(0, -size * 1.25), control: pt(-size * 0.34, -size * 0.6)); g.addQuadCurve(to: .zero, control: pt(size * 0.34, -size * 0.6)); g.fillPath()
          g.restoreGState()
        }
      }
      // The flame at the tip says if it goes.
      let tip = at(1), fl = 1 + sin(t * 6 + nd * 2) * 0.1 * i.a, r = (11 + i.a * 5 + i.h * 4) * (1 - i.g)
      g.setAlpha(i.al)
      func drop(_ r: Double, _ c: RGB) {
        g.fill(c); g.beginPath(); g.move(to: pt(tip.x, tip.y - r * 2.1 * fl))
        g.addQuadCurve(to: pt(tip.x, tip.y + r * 0.55), control: pt(tip.x + r, tip.y - r * 0.5)); g.addQuadCurve(to: pt(tip.x, tip.y - r * 2.1 * fl), control: pt(tip.x - r, tip.y - r * 0.5)); g.fillPath()
      }
      if r > 0.5 { drop(r + 2.5, d.ink); drop(r, tone(d, i, n)); drop(r * 0.42, RGB(0xffd166)) }
      i.px = tip.x; i.py = tip.y - 34; i.hitR = 34; i.hx = tip.x; i.hy = tip.y - 8
      g.setAlpha(1)
    }
    g.setLineCap(.butt)
    Weave.mesob(g, bx, by - 8)
  }

  /// Packs circles of these sizes into a circle of radius 1.
  private static func pack(_ rs: [Double]) -> [(x: Double, y: Double, r: Double)] {
    var p: [(x: Double, y: Double, r: Double)] = []
    for r in rs {
      var best: (Double, Double, Double)?, d = 0.0
      while best == nil {
        for k in 0..<60 {
          let a = Double(k) / 60 * tau + d * 9, x = cos(a) * d, y = sin(a) * d
          if p.allSatisfy({ max(abs($0.x - x), abs($0.y - y)) > $0.r + r + 0.03 }) { best = (x, y, r); break }
        }
        d += 0.012
      }
      p.append(best!)
    }
    return p
  }
  nonisolated(unsafe) private static var packed: [String] = []
  /// Tiles that unwind when the file goes. Exact copies are tied together.
  private static func files(_ g: CGContext, _ d: Dress, _ t: Double, _ L: [Bit]) {
    let ids = L.map(\.id)
    if packed != ids || L.contains(where: { $0.r == 0 }), !L.isEmpty {
      packed = ids
      let top = sqrt(max(0.0001, L.map(\.spec.gb).max() ?? 1))
      var k = 0.34, p: [(x: Double, y: Double, r: Double)] = []
      for _ in 0..<80 { p = pack(L.map { k * max(0.34, sqrt(max(0, $0.spec.gb)) / top) }); if (p.map { hypot($0.x, $0.y) + $0.r }.max() ?? 0) < 1 { break }; k *= 0.96 }
      for (n, i) in L.enumerated() { i.tx = X + W / 2 + p[n].x * 282; i.ty = Y + H / 2 + p[n].y * 282; i.r = p[n].r * 282 }
    }
    let copies = L.filter { $0.spec.group == "copies" }
    for (a, b) in zip(copies, copies.dropFirst()) {
      g.saveGState(); g.setAlpha(min(a.al, b.al) * (1 - max(a.g, b.g))); g.stroke(d.go, 3); g.setLineDash(phase: -t * 14, lengths: [7, 6])
      g.beginPath(); g.move(to: pt(a.tx, a.ty)); g.addQuadCurve(to: pt(b.tx, b.ty), control: pt((a.tx + b.tx) / 2 + 30, (a.ty + b.ty) / 2 + 40)); g.strokePath(); g.restoreGState()
    }
    for (n, i) in L.enumerated() {
      let nd = Double(n), r = i.r * 0.93 * i.grow * (1 + i.h * 0.05), x = i.tx, y = i.ty + sin(t * 0.8 + nd * 2) * 3, e = 1 - i.g
      i.px = x; i.py = y; i.hx = x; i.hy = y; i.hitR = r
      if i.g >= 1 { continue }
      g.saveGState(); g.translateBy(x: x, y: y); g.setAlpha(i.al); g.rotate(by: sin(t * 0.4 + nd) * 0.05 + i.g * 5)
      let s = r * e
      g.round(CGRect(x: -s, y: -s, width: s * 2, height: s * 2), s * 0.42, d.pin)
      g.round(CGRect(x: -s + 4, y: -s + 4, width: max(0, s * 2 - 8), height: max(0, s * 2 - 8)), s * 0.36, [Ink.purple, Ink.forest, Ink.cobalt, Ink.ink][n % 4].mix(d.go, i.a))
      g.stroke(i.a > 0.5 ? Ink.paper3 : Ink.marigold, max(2.5, r * 0.085)); g.beginPath()
      let turns = 3.1 * e
      var a = 0.0, first = true
      while a < turns * tau { let q = r * 0.74 * a / (3.1 * tau), p = pt(cos(a + t * (0.15 + i.h)) * q, sin(a + t * (0.15 + i.h)) * q); if first { g.move(to: p); first = false } else { g.addLine(to: p) }; a += 0.16 }
      g.strokePath(); g.restoreGState()
      if i.g > 0 {
        g.stroke(d.go, 3)
        g.line(stride(from: 0.0, through: 1, by: 0.05).map { u in pt(x + sin(u * 14 + t * 8) * 22 * (1 - i.g), y + u * (Y + H + 60 - y) * cl(i.g * 2)) })
      }
      if s > 22 { for (a, b) in [(-1.0, -1.0), (1, -1), (1, 1), (-1, 1)] { Weave.diamond(g, x + a * (s + 5) * 0.82, y + b * (s + 5) * 0.82, 4, d.pin) } }
    }
  }

  /// Star crosses. The buds around one are its files. Uninstalling folds it up petal by petal.
  private static func apps(_ g: CGContext, _ d: Dress, _ t: Double, _ L: [Bit]) {
    let spot: [(Double, Double, Double)] = [(0.31, 0.29, 1), (0.75, 0.25, 0.82), (0.3, 0.74, 0.78), (0.72, 0.66, 0.74), (0.52, 0.5, 0.48), (0.93, 0.47, 0.44), (0.53, 0.91, 0.42)]
    for (n, i) in L.enumerated() {
      let (a, b, k) = spot[n % 7], x = X + a * W, y = Y + b * H, r = 98 * k * i.grow * (1 + i.h * 0.07), turn = sin(t * 0.35 + Double(n)) * 0.06
      i.px = x; i.py = y; i.hx = x; i.hy = y; i.hitR = r * 1.05
      if i.g >= 1 { continue }
      g.saveGState(); g.translateBy(x: x, y: y); g.rotate(by: turn)
      for p in 0..<8 {
        let gone = cl(i.g * 9 - Double(p)), R = r * (p % 2 == 1 ? 0.66 : 1), w = R * 0.27
        if gone >= 1 { continue }
        g.saveGState(); g.rotate(by: Double(p) * tau / 8); g.translateBy(x: 0, y: gone * gone * 160); g.rotate(by: gone * 2.4); g.scaleBy(x: 1 - gone, y: 1); g.setAlpha(i.al * (1 - gone))
        let c = p % 2 == 1 ? d.stay[3] : tone(d, i, 0)
        func tip(_ e: Double, _ c: RGB) { g.fill(c); g.beginPath(); g.move(to: pt(0, -R - e)); g.addLine(to: pt(w + e, -R * 0.46)); g.addLine(to: .zero); g.addLine(to: pt(-w - e, -R * 0.46)); g.fillPath() }
        tip(3, d.pin); tip(0, c)
        g.setFillColor(red: 0, green: 0, blue: 0, alpha: 0.2); g.beginPath(); g.move(to: pt(0, -R)); g.addLine(to: pt(w, -R * 0.46)); g.addLine(to: .zero); g.fillPath()
        g.restoreGState()
      }
      let e = 1 - cl(i.g * 1.3)
      g.setAlpha(i.al * e); Weave.diamond(g, 0, 0, r * 0.24, d.pin); Weave.diamond(g, 0, 0, r * 0.18, d.stay[3]); Weave.diamond(g, 0, 0, r * 0.08, d.go)
      for (q, on) in i.spec.parts.prefix(8).enumerated() {
        let an = (Double(q) + 0.5) * tau / 8 + t * 0.04, dd = r * (1.02 + (on ? 0 : 0.12)) + sin(t * 1.3 + Double(q)) * 2, s = 5 + r * 0.045
        g.setAlpha(i.al * e * (on ? 1 : 0.35))
        let X1 = cos(an) * dd, Y1 = sin(an) * dd
        for (u, v) in [(0.0, -1.0), (1, 0), (0, 1), (-1, 0)] { Weave.diamond(g, X1 + u * s, Y1 + v * s, s * 0.8, on ? tone(d, i, 0) : d.pin) }
        Weave.diamond(g, X1, Y1, s * 0.6, d.stay[3])
      }
      g.restoreGState()
    }
  }

  /// A long woven panel. Every model owns some rows. Feature tassels hang beside it and light up while on.
  private static func ai(_ g: CGContext, _ d: Dress, _ t: Double, _ L: [Bit]) {
    let models = L.filter { !$0.spec.sw }, feats = L.filter(\.spec.sw), S0 = 25.0, N = 12, R = 22, cx = X + W / 2 - 20
    let total = models.reduce(0) { $0 + max(0.05, $1.spec.gb) }, pw = feats.reduce(0) { $0 + $1.o } / Double(max(1, feats.count))
    let hw = Double(N) * S0 / 2 + 12, top = Y - 4, bot = top + Double(R) * S0 + 4
    g.fill(d.pin); g.beginPath(); g.move(to: pt(cx - hw, top)); g.addLine(to: pt(cx + hw, top)); g.addLine(to: pt(cx + hw, bot - 90)); g.addLine(to: pt(cx, bot + 30)); g.addLine(to: pt(cx - hw, bot - 90)); g.fillPath()
    var row = 0
    for (n, i) in models.enumerated() {
      let rows = n == models.count - 1 ? R - row : Int((max(0.05, i.spec.gb) / total * Double(R)).rounded())
      i.px = cx; i.py = top + (Double(row) + Double(rows) / 2) * S0; i.box = CGRect(x: cx - hw, y: top + Double(row) * S0, width: hw * 2, height: Double(rows) * S0); i.hitR = 0
      for y in row..<max(row, row + rows) {
        for x in 0..<N {
          let px = cx + (Double(x) - Double(N) / 2 + 0.5) * S0, py = top + 8 + (Double(y) + 0.5) * S0
          if abs(px - cx) > hw - 14 - max(0, Double(y - R + 5)) * 34 { continue }
          let id = Double(x + y * 13), dead = cl(i.g * 2 - rnd(id)), k = i.grow * (1 - dead)
          let wave = max(0, sin(hypot(px - cx, py - top) * 0.03 - t * 2.4)) * pw, r = S0 * 0.56 * k * (1 + i.h * 0.08)
          if r < 0.5 { continue }
          g.setAlpha(i.al)
          let odd = (x + y) % 2 == 1
          Weave.diamond(g, px, py, r, odd ? d.stay[3] : tone(d, i, 0)); Weave.diamond(g, px, py, r * 0.62, d.pin)
          Weave.diamond(g, px, py, r * (0.26 + 0.26 * wave), (odd ? tone(d, i, 0) : d.stay[3]).mix(RGB(0xfff6d8), wave))
        }
      }
      row += rows
    }
    if models.isEmpty {
      for y in 0..<R { for x in 0..<N { let px = cx + (Double(x) - Double(N) / 2 + 0.5) * S0, py = top + 8 + (Double(y) + 0.5) * S0
        if abs(px - cx) > hw - 14 - max(0, Double(y - R + 5)) * 34 { continue }
        Weave.diamond(g, px, py, S0 * 0.4, (x + y) % 2 == 1 ? d.stay[3] : d.stay[0]); Weave.diamond(g, px, py, S0 * 0.24, d.pin) } }
    }
    g.setAlpha(1)
    let gap = min(100, (H - 40) / Double(max(1, feats.count)))
    for (n, i) in feats.enumerated() {
      let x = cx + hw + 42, y = top + 40 + Double(n) * gap, sw = sin(t * 1.2 + Double(n)) * 4, s = min(1, gap / 100)
      i.px = x; i.py = y + 28; i.hx = x; i.hy = y + 24 * s; i.hitR = 44 * s
      g.setAlpha(i.al * mix(0.4, 1, i.o)); g.stroke(d.pin, 2); g.beginPath(); g.move(to: pt(cx + hw, y - 22 * s)); g.addQuadCurve(to: pt(x, y), control: pt(x, y - 34 * s)); g.strokePath()
      Weave.diamond(g, x, y, 19 * s, d.pin); Weave.diamond(g, x, y, 14 * s, RGB(0x8d8064).mix(d.stay[0], i.o)); Weave.diamond(g, x, y, (6 + sin(t * 3 + Double(n)) * 2 * i.o) * s, d.stay[3])
      g.stroke(RGB(0x8d8064).mix(d.go, i.o), 2.4)
      for q in -3...3 { let q = Double(q); g.beginPath(); g.move(to: pt(x + q * 1.4, y + 18 * s)); g.addQuadCurve(to: pt(x + q * 4 + sw, y + 54 * s), control: pt(x + q * 2.5, y + 34 * s)); g.strokePath() }
      g.setAlpha(1)
    }
  }

  private static func edge(_ g: CGContext) {
    var y = Y + 12
    while y < Y + H - 6 { for x in [X + 9, X + W - 9] { Weave.diamond(g, x, y, 4.6, Int(y - Y) % 2 == 1 ? Ink.cream : Ink.gold) }; y += 15 }
  }

  /// Beads. Each string is one startup item and its beads run while it's on. Off, the string goes slack.
  private static func startup(_ g: CGContext, _ d: Dress, _ t: Double, _ L: [Bit], _ dt: Double) {
    g.round(CGRect(x: X, y: Y, width: W, height: H), 6, d.panel); edge(g)
    let gap = (H - 70) / Double(max(1, L.count))
    for (n, i) in L.enumerated() {
      let y = Y + 35 + gap * (Double(n) + 0.5), x0 = X + 34, w = W - 68, sag = (1 - i.o) * gap * 0.42, c = RGB(0x6d665c).mix(d.stay[n % 2 * 3], i.o), busy = i.spec.busy
      if i.ph == 0 { i.ph = rnd(Double(n)) }
      i.ph += dt * i.o * busy * 0.34
      i.px = X + W / 2; i.py = y - 22; i.box = CGRect(x: X, y: y - gap / 2, width: W, height: gap); i.hitR = 0
      func at(_ u: Double) -> CGPoint { pt(x0 + u * w, y + sin(u * .pi) * sag + sin(u * 40 - t * 12 * busy) * 1.2 * i.o * i.h) }
      g.setAlpha(i.al)
      if i.h > 0.02 { g.setFillColor(red: 1, green: 1, blue: 1, alpha: 0.07 * i.al); g.fill(CGRect(x: X + 14, y: y - gap / 2 + 2, width: (W - 28) * i.h, height: gap - 4)) }
      g.stroke(c, 1.5); g.line(stride(from: 0.0, through: 1.001, by: 0.04).map(at))
      let r0 = min(12, gap * 0.3)
      for q in 0..<23 {
        let u = (Double(q) / 23 + i.ph).truncatingRemainder(dividingBy: 1), u2 = mix(0.5 + (u - 0.5) * 0.34, u, i.o), p = at(u2)
        if q % 4 != 0 { g.dot(p.x, p.y, r0 * 5 / 12 * 0.8, RGB(0x57514a).mix(q % 2 == 1 ? Ink.cream : d.stay[0], i.o)) }
        else { Weave.diamond(g, p.x, p.y, r0, RGB(0x6d665c).mix(q % 8 != 0 ? d.go : Ink.teal, i.o)); Weave.diamond(g, p.x, p.y, r0 * 0.45, d.panel) }
      }
      for x in [x0 - 8, x0 + w + 8] { g.dot(x, y, 6, Ink.cream); g.dot(x, y, 2.4, d.panel) }
      g.setAlpha(1)
    }
  }

  /// A silver pendant: one part for each check. A loose part hangs on its thread until it's fixed.
  private static func security(_ g: CGContext, _ d: Dress, _ t: Double, _ L: [Bit]) {
    let cx = X + W / 2, cy = Y + 318, R = 190.0, n0 = Double(max(1, L.count))
    for s in [-1.0, 1] {
      var u = 0.0
      while u < 1 {
        let k = Int((u / 0.052).rounded()), x = cx + s * mix(16, 226, u), y = mix(cy - R - 14, Y - 8, u * u * 0.4 + u * 0.6)
        g.dot(x, y + sin(t + u * 6) * 1.5, 6 + (k % 3 == 0 ? 3 : 0), k % 3 == 0 ? d.go : Ink.cream); u += 0.052
      }
    }
    g.dot(cx, cy, R + 26, d.panel)
    for k in 0..<48 { let a = Double(k) / 48 * tau, l = max(0, cos(a - t * 0.9)); g.dot(cx + cos(a) * (R + 13), cy + sin(a) * (R + 13), 5, RGB(0x8f958c).mix(RGB(0xffffff), l * l)) }
    for (n, i) in L.enumerated() {
      let a = -tau / 4 + Double(n) * tau / n0, loose = 1 - i.o, sw = sin(t * 2.1) * 0.22 * loose, s = min(1, 6 / n0 * 1.1)
      var x = cx + cos(a) * 112, y = cy + sin(a) * 112, rot = a + tau / 4
      if loose > 0.01 {
        let hx = x, hy = y - 50
        y -= loose * 4; x += loose * 196 + sin(t * 2.1) * 16 * loose; y -= loose * 30; rot += loose * 0.7 + sw
        g.stroke(d.go, 2.4); g.beginPath(); g.move(to: pt(hx, hy + 60)); g.addQuadCurve(to: pt(x - 6, y - 4), control: pt(hx + 90, hy + 10)); g.strokePath()
      }
      g.saveGState(); g.translateBy(x: x, y: y); g.rotate(by: rot); g.scaleBy(x: (1 + i.h * 0.08) * s, y: (1 + i.h * 0.08) * s); g.setAlpha(i.al * i.grow)
      let c = d.go.mix(Ink.cream, i.o)
      func kite(_ k: Double, _ c: RGB) { g.fill(c); g.beginPath(); g.move(to: pt(0, -66 * k)); g.addLine(to: pt(50 * k, 6 * k)); g.addLine(to: pt(0, 62 * k)); g.addLine(to: pt(-50 * k, 6 * k)); g.fillPath() }
      kite(1, c); kite(0.8, d.panel); kite(0.66, d.go.mix(n % 2 == 1 ? Ink.gold : Ink.teal, i.o)); kite(0.4, d.panel); kite(0.26, c)
      g.restoreGState()
      i.px = x; i.py = y; i.hx = x; i.hy = y; i.hitR = 52 * s
    }
    let all = L.allSatisfy { $0.spec.ok }, pulse = 1 + sin(t * 2) * 0.05
    Weave.diamond(g, cx, cy, 34 * pulse, Ink.cream); Weave.diamond(g, cx, cy, 25 * pulse, d.panel); Weave.diamond(g, cx, cy, 15 * pulse, all ? Ink.grass : d.go)
    for k in -3...3 {
      let k = Double(k), x = cx + k * 30, y = cy + R + 22 - abs(k) * 7, s = sin(t * 1.5 + k) * 3
      g.stroke(Ink.cream, 1.5); g.line([pt(x, y), pt(x + s, y + 22)]); Weave.diamond(g, x + s, y + 30, 8, Ink.cream, sy: 1.3)
    }
  }

  /// Patches. A switch that's on is embroidered. Off, only the chalk outline is left.
  private static func tweaks(_ g: CGContext, _ d: Dress, _ t: Double, _ L: [Bit]) {
    g.round(CGRect(x: X, y: Y, width: W, height: H), 6, d.panel); edge(g)
    let n4 = L.count > 9 ? 4 : 3, cw = (W - 40) / Double(n4), ch = (H - 44) / Double(max(1, (L.count + n4 - 1) / n4))
    let sets: [[RGB]] = [[Ink.gold, RGB(0x1f1613), Ink.teal, RGB(0x1f1613), Ink.gold], [Ink.marigold, RGB(0x1f1613), Ink.cream, RGB(0x1f1613), Ink.teal], [Ink.grass, RGB(0x1f1613), Ink.gold, RGB(0x1f1613), Ink.marigold], [Ink.teal, RGB(0x1f1613), Ink.gold, RGB(0x1f1613), Ink.cream]]
    for (n, i) in L.enumerated() {
      let x = X + 20 + cw * (Double(n % n4) + 0.5), y = Y + 22 + ch * (Double(n / n4) + 0.5), r = min(cw, ch) * 0.46 * (1 + i.h * 0.06), turn = cos((1 - i.flip) * .pi * 2)
      i.px = x; i.py = y; i.box = CGRect(x: x - cw / 2, y: y - ch / 2, width: cw, height: ch); i.hitR = 0
      g.saveGState(); g.translateBy(x: x, y: y); g.setAlpha(i.al * i.grow); g.scaleBy(x: max(0.05, abs(turn)), y: 1)
      g.stroke(RGB(0x8b8378), 1.6); g.setLineDash(phase: 0, lengths: [5, 5]); g.beginPath(); g.move(to: pt(0, -r)); g.addLine(to: pt(r, 0)); g.addLine(to: pt(0, r)); g.addLine(to: pt(-r, 0)); g.closePath(); g.strokePath(); g.setLineDash(phase: 0, lengths: [])
      for (k, c) in sets[(n + n / 4) % 4].enumerated() { let q = cl(i.o * 1.6 - Double(4 - k) * 0.12); if q > 0.01 { Weave.diamond(g, 0, 0, r * (1 - Double(k) * 0.2) * q, c) } }
      if i.o > 0.5 { for (a, b) in [(1.0, 1.0), (1, -1), (-1, 1), (-1, -1)] { Weave.diamond(g, a * r * 0.78, b * r * 0.78, 5 + sin(t * 2 + Double(n)) * 0.8, Ink.cream) } }
      g.restoreGState()
    }
  }

  /// A loom that works by itself. The shuttle only flies while a job is on.
  nonisolated(unsafe) private static var loom = (sp: 0.0, row: 30.0, strip: CGImage?.none)
  private static func autopilot(_ g: CGContext, _ d: Dress, _ L: [Bit], _ dt: Double) {
    let on = Double(L.filter(\.spec.on).count), x0 = X + 30, w = W - 60, c = 9.0, cols = (w / c).rounded(.down), fell = Y + 250
    loom.sp = mix(loom.sp, on > 0 ? 0.35 + on * 0.28 : 0, 0.03); loom.row += dt * loom.sp * 1.6
    let row = Int(loom.row.rounded(.down)), u = loom.row - Double(row), dir = row % 2 == 1
    g.round(CGRect(x: X, y: Y + 8, width: W, height: 22), 6, RGB(0x6b3f1d)); g.round(CGRect(x: X, y: Y + H - 26, width: W, height: 26), 8, RGB(0x6b3f1d))
    for k in 0..<Int(cols) {
      let x = x0 + Double(k) * c + c / 2, up: Double = (k + row) % 2 == 1 ? 1 : -1, open = sin(u * .pi) * 13 * up
      g.stroke(k % 2 == 1 ? RGB(0xfdf6e0) : RGB(0xd5dbb4), 1.5); g.beginPath(); g.move(to: pt(x, Y + 30)); g.addQuadCurve(to: pt(x, fell), control: pt(x + open * 0.5, (Y + fell) / 2 + open)); g.strokePath()
    }
    let beat = max(0, 1 - abs(u - 0.97) * 14), by = Y + 108 + beat * 120 * cl(loom.sp * 2)
    g.round(CGRect(x: X + 8, y: by, width: W - 16, height: 15), 5, RGB(0x8c5626))
    let n = Int(((Y + H - 26 - fell) / c).rounded(.down)), sw = cols * c
    g.rect(x0, fell, sw, Double(n) * c, Ink.paper3)
    if loom.strip == nil, let q = Weave.bitmap(sw, 44 * c, scale: 1) {
      for (b, col) in [Ink.gold, Ink.cobalt, Ink.forest, Ink.teal].enumerated() { Weave.band(q, y: Double(b) * 11 * c, h: 11 * c, k: b + 1, col: col, goes: false, w: sw) }
      loom.strip = q.makeImage()
    }
    if let strip = loom.strip {
      for r in 0..<n {
        let q = row - r - 1, sy = Double(((q % 44) + 44) % 44) * c
        if r == 0 {
          let a = dir ? (1 - u) * sw : 0, b = dir ? sw : u * sw
          if b > a, let part = strip.cropping(to: CGRect(x: a, y: sy, width: b - a, height: c)) { Weave.draw(g, part, CGRect(x: x0 + a, y: fell, width: b - a, height: c)) }
        } else if let part = strip.cropping(to: CGRect(x: 0, y: sy, width: sw, height: c)) { Weave.draw(g, part, CGRect(x: x0, y: fell + Double(r) * c, width: sw, height: c)) }
      }
    }
    let p = dir ? 1 - u : u, sx = x0 + p * w, sy = fell - 16
    g.stroke(d.go, 2); g.line([pt(dir ? x0 + w : x0, fell), pt(sx, sy)])
    g.fill(RGB(0xb5712f)); g.beginPath(); g.move(to: pt(sx - 44, sy)); g.addQuadCurve(to: pt(sx + 44, sy), control: pt(sx, sy - 18)); g.addQuadCurve(to: pt(sx - 44, sy), control: pt(sx, sy + 18)); g.fillPath()
    g.fill(d.go); g.fillEllipse(in: CGRect(x: sx - 17, y: sy - 5.5, width: 34, height: 11))
    for i in L { i.px = nil; i.box = nil }
  }

  /// The hem. Every tassel is something that was removed. Putting it back pulls the thread up and weaves it in.
  private static func history(_ g: CGContext, _ d: Dress, _ t: Double, _ L: [Bit]) {
    let n = Double(max(1, L.count)), w = W / n, top = Y + 10, bh = 132.0, most = max(0.5, L.map(\.spec.gb).max() ?? 1)
    g.rect(X, top, W, bh, d.panel); g.rect(X, top, W, 5, d.pin); g.rect(X, top + bh - 5, W, 5, d.pin)
    for (k, i) in L.enumerated() {
      let cx = X + w * (Double(k) + 0.5), b = i.o
      i.px = cx; i.py = top + bh + 64; i.hx = cx; i.hy = top + bh + 110; i.hitR = min(60, w * 0.6); i.box = CGRect(x: X + w * Double(k), y: top, width: w, height: H - 20)
      g.saveGState(); g.setAlpha(i.al)
      let bx = X + w * Double(k) + 6, bw = w - 12, by = top + 11, bh2 = bh - 22, q = cl(b * 1.15)
      g.setFillColor(red: 90 / 255, green: 70 / 255, blue: 40 / 255, alpha: 0.13); g.fill(CGRect(x: bx, y: by, width: bw, height: bh2))
      g.setStrokeColor(red: 90 / 255, green: 70 / 255, blue: 40 / 255, alpha: 0.35); g.setLineWidth(1.5); g.setLineDash(phase: 0, lengths: [5, 4]); g.stroke(CGRect(x: bx + 4, y: by + 4, width: bw - 8, height: bh2 - 8)); g.setLineDash(phase: 0, lengths: [])
      if q > 0 {
        g.saveGState(); g.clip(to: CGRect(x: bx, y: by + bh2 * (1 - q), width: bw, height: bh2 * q)); g.translateBy(x: bx, y: 0)
        Weave.band(g, y: by, h: bh2, k: k + 1, col: d.stay[k % 4], goes: false, w: bw); g.restoreGState()
      }
      g.restoreGState()
      let L0 = (110 + 215 * sqrt(max(0.05, i.spec.gb) / most)) * (1 - b) * i.grow, y0 = top + bh, sway = sin(t * 1.1 + Double(k) * 0.9) * 10 + i.h * 8, col = i.spec.fixed ? d.pin : d.go
      g.saveGState(); g.setAlpha(i.al)
      if L0 > 6 {
        for q in 0..<15 {
          let f = Double(q - 7) / 7
          g.stroke(q % 3 != 0 ? col : col.mix(RGB(0x000000), 0.28), 3.2); g.beginPath(); g.move(to: pt(cx + f * 30, y0))
          g.addQuadCurve(to: pt(cx + f * 6, y0 + 44), control: pt(cx + f * 8, y0 + 24))
          g.addQuadCurve(to: pt(cx + f * 24 + sway + sin(t * 2 + Double(q)) * 2, y0 + 44 + L0 * (0.92 + rnd(Double(q + k * 20)) * 0.12)), control: pt(cx + f * 22 + sway * 0.3, y0 + 44 + L0 * 0.4))
          g.strokePath()
        }
        g.round(CGRect(x: cx - 13, y: y0 + 36, width: 26, height: 15), 5, d.pin); g.rect(cx - 12, y0 + 42, 24, 3, d.stay[3])
      }
      g.restoreGState()
    }
  }

  /// The thing under a point of the window.
  static func hit(_ list: [Bit], _ p: CGPoint) -> Bit? {
    let s = toScene(p)
    return list.first { $0.hitR > 0 && $0.px != nil && hypot($0.hx - s.x, $0.hy - s.y) < $0.hitR && !$0.gone }
      ?? list.first { $0.hitR == 0 && $0.box?.contains(s) == true && !$0.gone }
  }
}
