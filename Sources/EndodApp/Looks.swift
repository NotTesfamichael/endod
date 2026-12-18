import AppKit
import EndodCore
import SwiftUI

/// How the pages that free space are drawn. Bubbles is the default; Blocks is the other choice.
enum Look: String, CaseIterable, Identifiable {
  case bubbles, blocks
  var id: String { rawValue }
  var name: String { self == .bubbles ? "Bubbles" : "Blocks" }
}

/// Bubbles and Blocks for Caches, Projects, Files, Disk map and Apps.
/// Every thing shows its name and size all the time. Pointing lifts it, choosing it makes it pop.
/// Shapes are drawn on the stage's lower layer, which gets the ink outline and hard shadow.
/// Words and icons go on the top layer, so they sit cleanly on each colour.
@MainActor enum Looks {
  /// Every page but the Overview.
  static func on(_ p: Page) -> Bool { p != .overview }

  /// How big a thing is drawn. Things without a size (switches, checks) are all the same.
  static func weight(_ s: Spec) -> Double { s.gb > 0 ? s.gb : unit }
  /// The weight of a thing without a size: a fair share next to the sized things on the same page, or 1 when nothing has a size.
  private static var unit = 1.0
  /// What shows under the name: the size, or for switches and checks their state.
  static func value(_ s: Spec) -> String {
    if s.sw { return s.on ? "On" : "Off" }
    if s.act.isCheck { return s.sub }
    if s.act.isEntry { return s.on ? "Undone" : s.gb > 0 ? size(Int64(s.gb * 1e9)) : s.sub }
    return s.gb > 0 ? size(Int64(s.gb * 1e9)) : s.sub
  }
  /// The state that pops when it changes: chosen, or switched on.
  private static func state(_ s: Spec) -> Bool { s.sw ? s.on : s.sel && !s.ok }
  /// The colour a thing is drawn in: its own, pale when switched off, tomato as much as it's chosen.
  private static func fill(_ b: Bit, _ stay: RGB) -> RGB {
    let base = b.spec.sw && !b.spec.on ? stay.mix(sand, 0.78) : b.spec.act.isEntry && !b.spec.on && b.spec.fixed ? stay.mix(sand, 0.5) : stay
    return base.mix(Ink.go, b.spec.sw ? 0 : b.a)
  }

  /// One label, in page space.
  struct Label {
    var x, y: Double
    var lines: [String]
    var size: Double
    var gb: String
    var ink: RGB, halo: RGB?
    var icon: Icon
    var alpha: Double
    var left = false, w = 0.0, sub = ""
    /// Blocks only: where the size sits, at the bottom of the tile, and how big.
    var sizeY = 0.0, sizeSize = 16.0
  }
  enum Icon { case none, folder, doc(String), app(String) }
  /// A drop of water thrown out by a splash. It flies, falls and fades. Page space, points per second.
  struct Drop { var x, y, vx, vy, r, t0: Double; var c: RGB; var life = 0.7 }

  static var labels: [Label] = []
  private static var drops: [Drop] = []
  /// What the layout was made from, as one number, so a frame can tell it is unchanged without building any text.
  private static var layoutKey: Int?
  private static func layoutKey(_ tag: String, _ page: Page, _ list: [Bit], _ order: [String] = []) -> Int {
    var h = Hasher()
    h.combine(tag); h.combine(page.rawValue)
    for b in list { h.combine(b.id); h.combine(Int(weight(b.spec) * 100)) }
    h.combine(order)
    return h.finalize()
  }
  private static var more: Bit?
  /// How many of the biggest things each page skips, after "more" was clicked. Clicking it shows the next group.
  private static var skip: [Page: Int] = [:]
  /// How many real things are on the stage now, and whether "more" leads back to the start.
  private static var shownReal = 0, moreGoesBack = false
  /// A new page or look starts again from the biggest.
  private static var turnedOn: (Page, Look)?

  /// Was the "more" tile or bubble clicked? `s` is in page space.
  static func hitMore(_ s: CGPoint) -> Bool {
    guard let m = more, m.al > 0.5, let x = m.px else { return false }; let y = m.py
    if m.hitR > 0 { return hypot(x - s.x, y - s.y) < m.hitR }
    return m.box?.contains(s) == true
  }
  /// Shows the next group of smaller things, or the biggest again after the last group.
  static func turn(_ page: Page) {
    skip[page] = moreGoesBack ? 0 : (skip[page] ?? 0) + max(1, shownReal)
    turnedOn = (page, Play.shared.look)
    layoutKey = nil
    Show.shared.turns += 1
  }

  // MARK: - Drawing

  static func draw(_ g: CGContext, _ page: Page, _ list: [Bit], _ play: Play, _ d: Dress, _ t: Double) {
    labels = []
    let live = list.filter { $0.g < 1 || !$0.gone }
    let biggest = live.map(\.spec.gb).max() ?? 0
    unit = biggest > 0 ? biggest * 0.12 : 1
    for b in live { notice(b, play, page) }
    if let o = turnedOn, o != (page, play.look) { skip = [:]; turnedOn = nil }
    // After "more" was clicked, the biggest things step aside for the next group.
    var paged = live
    if let n = skip[page], n > 0 {
      if n < live.count { paged = Array(live.sorted { weight($0.spec) > weight($1.spec) }.dropFirst(n)) } else { skip[page] = 0 }
    }
    moreGoesBack = (skip[page] ?? 0) > 0
    switch play.look {
    case .bubbles: bubbles(g, page, paged, play, d, t)
    case .blocks: blocks(g, page, paged, play, d, t)
    }
    drawDrops(g, play)
  }

  /// Turns a change of choice into a pop, the size rising and a few drops.
  private static func notice(_ b: Bit, _ play: Play, _ page: Page) {
    let sel = state(b.spec)
    guard let was = b.lastPick else { b.lastPick = sel; return }
    guard was != sel else { return }
    b.lastPick = sel; b.popT = play.t
    guard !play.still, let x = b.px else { return }
    let at = Scenes.toWin(x, b.py)
    if b.spec.sw { play.pop(sel ? "On" : "Off", at.x, at.y) } else if b.spec.gb > 0.05 { play.pop((sel ? "+" : "−") + size(Int64(b.spec.gb * 1e9)), at.x, at.y) }
    let r = max(30, b.hitR > 0 ? b.hitR : min(b.box?.width ?? 60, b.box?.height ?? 60) / 2)
    if play.look == .bubbles { splash(b, x, b.py, r, sel && !b.spec.sw ? Ink.go : Ink.paper3, play); return }
    for k in 0..<9 {
      let a = Double(k) / 9 * tau + rnd(Double(k) + play.t) * 0.4, sp = 70 + rnd(Double(k) * 3 + play.t) * 70
      drops.append(Drop(x: x + cos(a) * r * 0.9, y: b.py + sin(a) * r * 0.9, vx: cos(a) * sp, vy: sin(a) * sp, r: 3 + rnd(Double(k) * 7) * 4, t0: play.t, c: sel && !b.spec.sw ? Ink.go : Ink.paper3))
    }
  }

  private static func drawDrops(_ g: CGContext, _ play: Play) {
    drops.removeAll { play.t - $0.t0 > $0.life }
    for p in drops {
      let a = play.t - p.t0, u = a / p.life
      // Where it is now, falling under gravity, and which way it's moving, to stretch it that way.
      let x = p.x + p.vx * a, y = p.y + p.vy * a + 600 * a * a, vx = p.vx, vy = p.vy + 1200 * a
      let speed = max(1, hypot(vx, vy)), stretch = 1 + min(1.4, speed / 500), rr = p.r * (1 - u * 0.5)
      g.saveGState(); g.setAlpha(1 - u * u)
      g.translateBy(x: x, y: y); g.rotate(by: atan2(vy, vx))
      g.fill(p.c); g.fillEllipse(in: CGRect(x: -rr * stretch, y: -rr, width: rr * 2 * stretch, height: rr * 2))
      g.setFillColor(red: 1, green: 1, blue: 1, alpha: 0.75); g.fillEllipse(in: CGRect(x: -rr * 0.2, y: -rr * 0.6, width: rr * 0.7, height: rr * 0.45))
      g.restoreGState()
    }
  }

  /// A water bubble bursts with water when it's chosen or let go: drops fly out and fall, it wobbles hard,
  /// and its neighbours are knocked away and wobble too, more the closer they are.
  private static func splash(_ b: Bit, _ x: Double, _ y: Double, _ r: Double, _ c: RGB, _ play: Play) {
    let tint = c.mix(RGB(0xffffff), 0.15)
    for k in 0..<22 {
      let seed = Double(k) * 7.3 + play.t
      let a = Double(k) / 22 * tau + (rnd(seed) - 0.5) * 0.5, sp = 160 + rnd(seed + 1) * 320
      drops.append(Drop(x: x + cos(a) * r * 0.85, y: y + sin(a) * r * 0.85, vx: cos(a) * sp, vy: sin(a) * sp - 140,
                        r: 2.5 + rnd(seed + 2) * (k % 5 == 0 ? 7 : 4), t0: play.t, c: tint, life: 0.6 + rnd(seed + 3) * 0.5))
    }
    guard var me = bodies[b.id] else { return }
    me.amp = 0.16; bodies[b.id] = me
    for (id, o) in Array(bodies) where id != b.id {
      let dx = o.x - x, dy = o.y - y, dist = max(1, hypot(dx, dy)), reach = r + o.r + 140
      guard dist < reach else { continue }
      let f = 1 - dist / reach
      var n = o
      n.vx += dx / dist * 14 * f; n.vy += dy / dist * 14 * f
      n.amp = min(0.14, n.amp + 0.11 * f)
      bodies[id] = n
    }
  }

  /// A squash, then a bounce past full size, then settled. 1 when nothing is happening.
  private static func popScale(_ b: Bit, _ t: Double) -> Double {
    let u = (t - b.popT) / 0.55
    guard u >= 0 && u < 1 else { return 1 }
    return 1 - 0.13 * cos(u * .pi * 2.2) * exp(-u * 4.5)
  }
  /// A short shake for something that can't be chosen.
  private static func shake(_ b: Bit, _ t: Double) -> Double {
    let u = (t - b.nopeT) / 0.45
    guard u >= 0 && u < 1 else { return 0 }
    return sin(u * .pi * 4) * 7 * (1 - u)
  }

  static func color(_ d: Dress, _ n: Int) -> RGB { d.stay[n % d.stay.count] }
  static let sand = RGB(0xd9caa6), skipped = RGB(0xcdbd98)
  /// Ink on light colours, paper on dark ones.
  static func ink(on c: RGB) -> RGB { c.r * 0.3 + c.g * 0.59 + c.b * 0.11 > 120.0 / 255 ? Ink.ink : Ink.paper3 }

  private static func icon(_ page: Page, _ s: Spec) -> Icon {
    if case .dir = s.act { return .folder }
    switch page {
    case .files, .map:
      let ext = (s.name as NSString).pathExtension.uppercased()
      return .doc(ext.count <= 4 ? ext : String(ext.prefix(4)))
    case .apps: return .app(String(s.name.prefix(1)).uppercased())
    case .caches, .projects: return .folder
    default: return .none
    }
  }

  /// The things to draw, biggest first, with the smallest grouped into one "more" when there isn't room.
  private static func ordered(_ list: [Bit], keep: Int) -> [Bit] {
    let top = Array(list.sorted { weight($0.spec) > weight($1.spec) })
    let m = more ?? Bit(Spec(id: "more", name: ""))
    m.al = 1; m.grow = 1; more = m
    guard top.count > keep else {
      shownReal = top.count
      // The last group: the tile leads back to the biggest.
      guard moreGoesBack else { m.al = 0; return top }
      // As big as the smallest thing beside it, so it has room for its words. It shows no size.
      m.spec = Spec(id: "more", name: "Back to the biggest", sub: "back", gb: top.map(\.spec.gb).filter { $0 > 0 }.min() ?? 0, lock: true, group: "more")
      return top + [m]
    }
    shownReal = keep
    let rest = top.dropFirst(keep), gb = rest.reduce(0) { $0 + $1.spec.gb }
    m.spec = Spec(id: "more", name: "\(rest.count) more", sub: "", gb: gb, lock: true, group: "more")
    return Array(top.prefix(keep)) + [m]
  }

  // MARK: Places you chose

  /// Where the person put things, per page. Bubbles keep a spot, blocks keep an order. Saved between launches.
  private static func placesKey(_ page: Page) -> String { "places." + page.rawValue }
  private static func orderKey(_ page: Page) -> String { "order." + page.rawValue }
  private static func savedPlaces(_ page: Page) -> [String: [Double]] { UserDefaults.standard.dictionary(forKey: placesKey(page)) as? [String: [Double]] ?? [:] }
  private static func savedOrder(_ page: Page) -> [String] { UserDefaults.standard.stringArray(forKey: orderKey(page)) ?? [] }
  /// Forgets every place the person chose, on every page.
  static func resetPlaces() {
    for p in Page.allCases { UserDefaults.standard.removeObject(forKey: placesKey(p)); UserDefaults.standard.removeObject(forKey: orderKey(p)) }
    layoutKey = nil; bodies = [:]; tiles = [:]
  }

  // MARK: Dragging

  /// The thing being dragged, where it was picked up from its middle, and where the pointer is. Page space.
  private static var held: (id: String, dx: Double, dy: Double, x: Double, y: Double)?
  private static var heldPage = Page.overview
  static var dragging: Bool { held != nil }

  static func pick(_ b: Bit, at p: CGPoint, page: Page) {
    guard b.id != "more", let x = b.px else { return }
    held = (b.id, p.x - x, p.y - b.py, p.x, p.y); heldPage = page
    Sound.blip(420, 0.04, 520)
  }
  static func move(to p: CGPoint) { if var h = held { h.x = p.x; h.y = p.y; held = h } }
  /// Lets go: on another thing the two swap places; on empty space a bubble stays where it was dropped.
  static func drop(at p: CGPoint) {
    guard let h = held else { return }
    held = nil
    let page = heldPage, cx = p.x - h.dx, cy = p.y - h.dy
    if Play.shared.look == .bubbles {
      guard var me = bodies[h.id] else { return }
      let other = bodies.first { $0.key != h.id && $0.key != "more" && hypot($0.value.hx - cx, $0.value.hy - cy) < $0.value.r }
      if let (oid, o) = other {
        bodies[oid]?.hx = me.hx; bodies[oid]?.hy = me.hy
        me.hx = o.hx; me.hy = o.hy
      } else { me.hx = cx; me.hy = cy }
      me.amp = 0.1
      bodies[h.id] = me
      settleHomes(pinned: other == nil ? h.id : nil)
      var saved = savedPlaces(page)
      for (id, b) in bodies where id != "more" { saved[id] = [b.hx, b.hy] }
      UserDefaults.standard.set(saved, forKey: placesKey(page))
    } else {
      guard let target = tiles.first(where: { $0.key != h.id && $0.key != "more" && $0.value.target.contains(CGPoint(x: p.x, y: p.y)) })?.key else { return }
      var order = shownOrder
      if let a = order.firstIndex(of: h.id), let b = order.firstIndex(of: target) { order.swapAt(a, b) }
      let keep = savedOrder(page).filter { !order.contains($0) }
      UserDefaults.standard.set(order.filter { $0 != "more" } + keep, forKey: orderKey(page))
      layoutKey = nil
    }
    Sound.blip(560, 0.05, 700)
  }

  // MARK: Bubbles

  /// A bubble that moves: where it is, how fast, where it wants to be, and how big.
  struct Body {
    var x, y: Double; var vx = 0.0, vy = 0.0; var hx, hy, r: Double
    /// How hard the surface is wobbling, and where the wobble is in its swing.
    var amp = 0.0, phase = 0.0
  }
  private static var bodies: [String: Body] = [:]
  private static var bubblesShown: [Bit] = []
  private static let area = CGRect(x: Scenes.X, y: Scenes.Y, width: Scenes.W, height: Scenes.H)

  private static func bubbles(_ g: CGContext, _ page: Page, _ list: [Bit], _ play: Play, _ d: Dress, _ t: Double) {
    let key = layoutKey("b", page, list)
    if key != layoutKey {
      layoutKey = key
      let (shown, spots) = packBubbles(list, area)
      bubblesShown = shown
      let saved = savedPlaces(page)
      var next: [String: Body] = [:]
      for s in spots {
        let home = saved[s.id].map { ($0[0], $0[1]) } ?? (s.x, s.y)
        if let old = bodies[s.id] { next[s.id] = Body(x: old.x, y: old.y, vx: old.vx, vy: old.vy, hx: home.0, hy: home.1, r: s.r) }
        else { next[s.id] = Body(x: home.0, y: home.1, hx: home.0, hy: home.1, r: s.r) }
      }
      bodies = next
      settleHomes(pinned: nil)
    }
    var byID: [String: Bit] = [:]
    for b in list { byID[b.id] = b }
    let shown = bubblesShown.map { old in old.id == "more" ? (more ?? old) : (byID[old.id] ?? old) }
    step(shown, play)
    // The one in hand is drawn last, over the others.
    let order = shown.enumerated().sorted { (a, b) in (a.element.id == held?.id ? 1 : 0, a.element.h) < (b.element.id == held?.id ? 1 : 0, b.element.h) }
    for (n, b) in order {
      guard let body = bodies[b.id] else { continue }
      let inHand = b.id == held?.id
      let x = body.x + shake(b, t), y = body.y + (play.still || inHand ? 0 : sin(t * 1.1 + Double(n) * 1.7) * 3)
      let r = radius(b, body, t) * (inHand ? 1.06 : 1)
      b.px = x; b.py = y; b.hx = x; b.hy = y; b.hitR = r; b.box = nil
      guard r > 1 else { continue }
      let stay = b.id == "more" ? sand : b.spec.lock ? skipped : color(d, n)
      let fill = fill(b, stay)
      g.saveGState(); g.setAlpha(b.al * (1 - b.g * 0.6))
      let body3 = water(g, x, y, r, tint: fill, ground: d.bg, dashed: b.spec.lock && b.id != "more", t: play.still ? 0 : t, seed: Double(n), amp: play.still ? 0 : body.amp, phase: body.phase)
      g.restoreGState()
      let fs = body.r > 70 ? 15.5 : 12.5, f = fit(b.spec.name, fs, r * 1.66 - 14, 2)
      b.cut = f.cut
      labels.append(Label(x: x, y: y, lines: f.lines, size: f.size, gb: b.id == "more" ? (b.spec.gb > 0.0005 && b.spec.sub != "back" ? size(Int64(b.spec.gb * 1e9)) : "") : value(b.spec), ink: ink(on: body3), halo: body3,
                          icon: b.id == "more" ? .none : icon(page, b.spec), alpha: b.al * (1 - b.g)))
    }
  }

  /// How big a bubble is right now: bigger while chosen (so it pushes the others aside), while pointed at, and while popping.
  private static func radius(_ b: Bit, _ body: Body, _ t: Double) -> Double {
    body.r * (1 + 0.14 * (b.spec.sw ? 0 : b.a)) * (1 + 0.06 * b.h) * popScale(b, t) * (1 - b.g)
  }

  /// One frame of the bubbles: each one springs toward its spot, the one in hand follows the pointer, and none overlap.
  private static func step(_ shown: [Bit], _ play: Play) {
    let ids = shown.map(\.id), k = play.still ? 1 : min(1, play.dt * 60)
    let rs = Dictionary(shown.compactMap { b in bodies[b.id].map { (b.id, radius(b, $0, play.t)) } }, uniquingKeysWith: { a, _ in a })
    for id in ids {
      guard var b = bodies[id] else { continue }
      if let h = held, h.id == id {
        b.x = h.x - h.dx; b.y = h.y - h.dy; b.vx = 0; b.vy = 0
      } else if play.still {
        b.x = b.hx; b.y = b.hy
      } else {
        b.vx = (b.vx + (b.hx - b.x) * 0.05 * k) * pow(0.8, k); b.vy = (b.vy + (b.hy - b.y) * 0.05 * k) * pow(0.8, k)
        b.x += b.vx * k; b.y += b.vy * k
      }
      b.amp *= pow(0.93, k); b.phase += play.dt * 13
      if hypot(b.vx, b.vy) > 1.5 && !play.still { b.amp = max(b.amp, min(0.05, hypot(b.vx, b.vy) * 0.004)) }
      bodies[id] = b
    }
    // Push apart. The one in hand doesn't give way.
    for _ in 0..<(play.still ? 12 : 3) {
      for i in 0..<ids.count {
        for j in (i + 1)..<max(i + 1, ids.count) {
          guard var a = bodies[ids[i]], var c = bodies[ids[j]], let ra = rs[ids[i]], let rc = rs[ids[j]] else { continue }
          let dx = c.x - a.x, dy = c.y - a.y, dist = max(0.01, hypot(dx, dy)), over = ra + rc + 8 - dist
          guard over > 0 else { continue }
          let ux = dist > 0.02 ? dx / dist : 1, uy = dist > 0.02 ? dy / dist : 0
          let aHeld = ids[i] == held?.id, cHeld = ids[j] == held?.id
          let fa = aHeld ? 0 : cHeld ? 1 : 0.5, fc = 1 - fa
          a.x -= ux * over * fa; a.y -= uy * over * fa; c.x += ux * over * fc; c.y += uy * over * fc
          // Bumping makes both wobble a little.
          if !play.still && over > 1.5 { a.amp = min(0.12, a.amp + over * 0.0015); c.amp = min(0.12, c.amp + over * 0.0015) }
          bodies[ids[i]] = a; bodies[ids[j]] = c
        }
      }
      for id in ids where id != held?.id {
        guard var b = bodies[id], let r = rs[id] else { continue }
        b.x = cl(b.x, area.minX + r + 2, max(area.minX + r + 2, area.maxX - r - 2)); b.y = cl(b.y, area.minY + r + 2, max(area.minY + r + 2, area.maxY - r - 2))
        bodies[id] = b
      }
    }
  }

  /// Moves the spots apart until none overlap and all are inside the page. A pinned spot stays where it was dropped.
  private static func settleHomes(pinned: String?) {
    let ids = Array(bodies.keys).sorted()
    for _ in 0..<80 {
      var moved = false
      for i in 0..<ids.count {
        for j in (i + 1)..<max(i + 1, ids.count) {
          guard var a = bodies[ids[i]], var c = bodies[ids[j]] else { continue }
          let dx = c.hx - a.hx, dy = c.hy - a.hy, dist = max(0.01, hypot(dx, dy)), over = a.r + c.r + 10 - dist
          guard over > 0.5 else { continue }
          let ux = dist > 0.02 ? dx / dist : 1, uy = dist > 0.02 ? dy / dist : 0
          let fa = ids[i] == pinned ? 0 : ids[j] == pinned ? 1 : 0.5
          a.hx -= ux * over * fa; a.hy -= uy * over * fa; c.hx += ux * over * (1 - fa); c.hy += uy * over * (1 - fa)
          bodies[ids[i]] = a; bodies[ids[j]] = c; moved = true
        }
      }
      for id in ids {
        guard var b = bodies[id] else { continue }
        b.hx = cl(b.hx, area.minX + b.r + 4, max(area.minX + b.r + 4, area.maxX - b.r - 4)); b.hy = cl(b.hy, area.minY + b.r + 4, max(area.minY + b.r + 4, area.maxY - b.r - 4))
        bodies[id] = b
      }
      if !moved { break }
    }
  }

  /// Places the bubbles as close to the middle as they fit, biggest first. Leaves out the smallest when there isn't room.
  private static func packBubbles(_ list: [Bit], _ area: CGRect) -> ([Bit], [(id: String, x: Double, y: Double, r: Double)]) {
    let minR = 46.0
    for keep in stride(from: min(list.count, 12), through: 1, by: -1) {
      let items = ordered(list, keep: keep)
      let top = max(0.0001, items.map { weight($0.spec) }.max() ?? 1)
      var k = 150 / sqrt(top)
      // Bubbles of one size may all get small; when sizes differ, the biggest stays big enough to stand out.
      let same = items.allSatisfy { abs(weight($0.spec) - top) < 0.0001 || $0.id == "more" }
      while k * sqrt(top) >= (same ? minR : 78) {
        var out: [(id: String, x: Double, y: Double, r: Double)] = []
        var ok = true
        for b in items {
          // Room to grow when chosen.
          let r = max(minR, k * sqrt(max(0, b.id == "more" ? min(b.spec.gb, top) : weight(b.spec))))
          var best: (Double, Double)?
          var dd = 0.0
          while best == nil && dd < max(area.width, area.height) {
            var a = 0.0
            while a < tau {
              let x = area.midX + cos(a) * dd, y = area.midY + sin(a) * dd * 0.95
              if x - r >= area.minX + 4, y - r >= area.minY + 4, x + r <= area.maxX - 4, y + r <= area.maxY - 4,
                 out.allSatisfy({ hypot($0.x - x, $0.y - y) > $0.r + r + 14 }) { best = (x, y); break }
              a += max(0.05, 6 / (dd + 1))
            }
            dd += 4
          }
          guard let (x, y) = best else { ok = false; break }
          out.append((b.id, x, y, r))
        }
        if ok { return (items, out) }
        k *= 0.94
      }
    }
    return ([], [])
  }

  /// The outline of a water bubble: a circle whose edge ripples. It always moves a little, and much more after a splash.
  private static func blob(_ x: Double, _ y: Double, _ r: Double, _ amp: Double, _ phase: Double, _ t: Double, _ seed: Double) -> CGPath {
    let p = CGMutablePath(), n = 72
    for k in 0...n {
      let a = Double(k) / Double(n) * tau
      let calm = 0.0
      let shake = amp * (sin(a * 3 + phase) * 0.7 + sin(a * 5 - phase * 1.3 + seed) * 0.3) * cos(phase * 0.5)
      let rr = r * (1 + calm + shake), q = CGPoint(x: x + cos(a) * rr, y: y + sin(a) * rr)
      if k == 0 { p.move(to: q) } else { p.addLine(to: q) }
    }
    p.closeSubpath()
    return p
  }

  /// A bubble of coloured water: deep at the edge and bright where light comes through, with light bending inside,
  /// a long shine across the top, a small sparkle, and a soft glow at the bottom where light leaves.
  /// Returns the colour behind the words.
  @discardableResult
  private static func water(_ g: CGContext, _ x: Double, _ y: Double, _ r: Double, tint: RGB, ground: RGB, dashed: Bool, t: Double, seed: Double, amp: Double, phase: Double) -> RGB {
    // At rest she's round and drawn from a picture; only while splashing is the outline worked out and cut each frame.
    let splashing = amp > 0.004
    let shape = splashing ? blob(x, y, r, amp, phase, t, seed) : nil
    func c(_ v: RGB, _ a: Double) -> CGColor { CGColor(srgbRed: v.r, green: v.g, blue: v.b, alpha: a) }
    let light = tint.mix(RGB(0xffffff), 0.55), mid = ground.mix(tint, 0.78)
    g.saveGState()
    if let shape { g.addPath(shape); g.clip() }
    // The still parts (body, thick rim, glow, shine) come from a picture painted once.
    let px = max(1, min(3, (abs(g.userSpaceToDeviceSpaceTransform.a) * 4).rounded() / 4))
    if let (image, rk) = waterImage(r: r, tint: tint, ground: ground, round: !splashing, px: px, screen: g.colorSpace) {
      let R = rk * (splashing ? 1.2 : 1.02) * r / rk
      g.saveGState(); g.translateBy(x: x - R, y: y + R); g.scaleBy(x: 1, y: -1)
      // The picture is already about the right size, so a quick scale looks the same.
      g.interpolationQuality = .none
      g.draw(image, in: CGRect(x: 0, y: 0, width: R * 2, height: R * 2))
      g.restoreGState()
    }
    // Light bending through the water: soft bright ribbons that drift.
    g.setLineCap(.round)
    for k in 0..<3 {
      let kk = Double(k), yy = y - r * 0.2 + kk * r * 0.22
      // Across the bubble at that height, kept inside its edge.
      let half = sqrt(max(0, r * r - (yy - y) * (yy - y))) - r * 0.08
      guard half > 4 else { continue }
      let path = CGMutablePath()
      for q in 0...16 {
        let u = Double(q) / 16, px = x - half + u * half * 2
        let py = yy + sin(u * 5 + t * 0.9 + kk * 1.7 + seed) * r * 0.07 + sin(u * 11 - t * 1.3 + kk) * r * 0.025
        if q == 0 { path.move(to: CGPoint(x: px, y: py)) } else { path.addLine(to: CGPoint(x: px, y: py)) }
      }
      g.addPath(path); g.setStrokeColor(c(RGB(0xffffff), 0.16 - kk * 0.025)); g.setLineWidth(r * (0.05 - kk * 0.008)); g.strokePath()
    }
    // A thin bright edge where the surface turns away.
    if let shape { g.addPath(shape) } else { g.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)) }
    g.setStrokeColor(c(light, 0.6)); g.setLineWidth(2); g.strokePath()
    if dashed {
      g.setStrokeColor(Ink.ink.cg); g.setLineWidth(2); g.setLineDash(phase: 0, lengths: [7, 5])
      g.strokeEllipse(in: CGRect(x: x - r + 7, y: y - r + 7, width: (r - 7) * 2, height: (r - 7) * 2)); g.setLineDash(phase: 0, lengths: [])
    }
    g.restoreGState()
    return mid
  }

  /// Pictures of a bubble's still parts, by size (in steps of 4 points) and colour (in small steps).
  /// A colour that's changing makes a few pictures on the way; the store is emptied when it holds too many.
  private static var waterImages: [String: CGImage] = [:], waterBytes = 0
  private static func waterImage(r: Double, tint: RGB, ground: RGB, round: Bool, px: Double, screen: CGColorSpace?) -> (CGImage, Double)? {
    let rk = max(8, (r / 4).rounded() * 4)
    func q(_ v: RGB) -> RGB { RGB(r: (v.r * 48).rounded() / 48, g: (v.g * 48).rounded() / 48, b: (v.b * 48).rounded() / 48) }
    let tint = q(tint), ground = q(ground)
    let key = "\(screen?.name.map { $0 as String } ?? "") \(round) \(px) \(Int(rk)) \(tint.r) \(tint.g) \(tint.b) \(ground.r) \(ground.g) \(ground.b)"
    if let im = waterImages[key] { return (im, rk) }
    // Kept to about 32 MB of pictures; past that, they're all painted again as needed.
    if waterBytes > 32_000_000 { waterImages.removeAll(); waterBytes = 0 }
    let R = rk * (round ? 1.02 : 1.2), side = Int((R * 2 * px).rounded(.up))
    // Made in the screen's own colours and pixel order, so drawing it is a plain copy with no conversion.
    // A screen space that can't hold 8-bit colour (wide range or linear) falls back to sRGB.
    let srgb = CGColorSpace(name: CGColorSpace.sRGB)!
    let usable = screen.flatMap { $0.model == .rgb && !CGColorSpaceUsesExtendedRange($0) && !CGColorSpaceUsesITUR_2100TF($0) ? $0 : nil }
    let info = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
    guard let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: usable ?? srgb, bitmapInfo: info)
      ?? CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: srgb, bitmapInfo: info) else { return nil }
    // Drawn with y pointing down and the bubble's middle at (0, 0), like the page.
    ctx.scaleBy(x: px, y: px); ctx.translateBy(x: 0, y: R * 2); ctx.scaleBy(x: 1, y: -1); ctx.translateBy(x: R, y: R)
    let space = CGColorSpace(name: CGColorSpace.sRGB), r = rk
    // At rest the picture is the bubble itself, round; while splashing the page cuts it to the moving outline instead.
    if round { ctx.addEllipse(in: CGRect(x: -r, y: -r, width: r * 2, height: r * 2)); ctx.clip() }
    func c(_ v: RGB, _ a: Double) -> CGColor { CGColor(srgbRed: v.r, green: v.g, blue: v.b, alpha: a) }
    let light = tint.mix(RGB(0xffffff), 0.55), mid = ground.mix(tint, 0.78), deep = tint.mix(Ink.ink, 0.5)
    // Body: light comes in from the top left, the far side is deep.
    if let body = CGGradient(colorsSpace: space, colors: [c(light, 1), c(mid, 1), c(deep, 1)] as CFArray, locations: [0, 0.55, 1]) {
      ctx.drawRadialGradient(body, startCenter: CGPoint(x: -r * 0.3, y: -r * 0.35), startRadius: 0, endCenter: CGPoint(x: r * 0.1, y: r * 0.1), endRadius: r * 1.25, options: [.drawsAfterEndLocation])
    }
    // A darker band inside the lower edge, where the water is thickest.
    if let rim = CGGradient(colorsSpace: space, colors: [c(deep, 0), c(deep, 0.55)] as CFArray, locations: [0.7, 1]) {
      ctx.drawRadialGradient(rim, startCenter: CGPoint(x: -r * 0.12, y: -r * 0.16), startRadius: 0, endCenter: CGPoint(x: -r * 0.12, y: -r * 0.16), endRadius: r * 1.12, options: [.drawsAfterEndLocation])
    }
    // Glow at the bottom right, where light leaves the water.
    if let glow = CGGradient(colorsSpace: space, colors: [c(light, 0.75), c(light, 0)] as CFArray, locations: [0, 1]) {
      ctx.drawRadialGradient(glow, startCenter: CGPoint(x: r * 0.38, y: r * 0.55), startRadius: 0, endCenter: CGPoint(x: r * 0.38, y: r * 0.55), endRadius: r * 0.45, options: [])
    }
    // The long shine across the top left, and a sparkle.
    ctx.setLineCap(.round)
    ctx.setStrokeColor(c(RGB(0xffffff), 0.8)); ctx.setLineWidth(max(2, r * 0.07))
    ctx.addArc(center: .zero, radius: r * 0.78, startAngle: .pi * 1.08, endAngle: .pi * 1.42, clockwise: false); ctx.strokePath()
    ctx.setStrokeColor(c(RGB(0xffffff), 0.45)); ctx.setLineWidth(max(1.2, r * 0.03))
    ctx.addArc(center: .zero, radius: r * 0.7, startAngle: .pi * 1.5, endAngle: .pi * 1.62, clockwise: false); ctx.strokePath()
    ctx.setFillColor(c(RGB(0xffffff), 0.95)); ctx.fillEllipse(in: CGRect(x: -r * 0.5, y: -r * 0.52, width: r * 0.13, height: r * 0.1))
    guard let im = ctx.makeImage() else { return nil }
    waterImages[key] = im; waterBytes += im.bytesPerRow * im.height
    return (im, rk)
  }

  // MARK: Blocks

  /// A tile that moves toward its place in the map.
  struct Tile { var now: CGRect; var target: CGRect }
  private static var tiles: [String: Tile] = [:]
  private static var shownOrder: [String] = []
  private static var blocksShown: [Bit] = []

  private static func blocks(_ g: CGContext, _ page: Page, _ list: [Bit], _ play: Play, _ d: Dress, _ t: Double) {
    let saved = savedOrder(page)
    let key = layoutKey("q", page, list, saved)
    if key != layoutKey {
      layoutKey = key
      // Fewer tiles until every one is big enough for a name and a size.
      var rects: [(String, CGRect)] = []
      for keep in stride(from: min(list.count, 14), through: 1, by: -1) {
        var shown = ordered(list, keep: keep)
        // The person's order first, then the rest biggest first. "More" stays last.
        let rank = Dictionary(saved.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
        let m = shown.last?.id == "more" ? shown.removeLast() : nil
        shown = shown.enumerated().sorted { (rank[$0.element.id] ?? 1000 + $0.offset) < (rank[$1.element.id] ?? 1000 + $1.offset) }.map(\.element)
        if let m { shown.append(m) }
        blocksShown = shown
        // Each tile gets at least room for a name and a size, however small it is next to the biggest.
        let sq = Scenes.squares(shown, area, least: 88 * 64 * 1.8 / max(1, area.width * area.height))
        rects = sq.map { ($0.bit.id, $0.r) }
        if sq.allSatisfy({ $0.r.width >= 88 && $0.r.height >= 64 }) { break }
      }
      shownOrder = rects.map(\.0)
      var next: [String: Tile] = [:]
      for (id, r) in rects { next[id] = Tile(now: tiles[id]?.now ?? r, target: r) }
      tiles = next
    }
    var byID: [String: Bit] = [:]
    for b in list { byID[b.id] = b }
    let shown = blocksShown.map { old in old.id == "more" ? (more ?? old) : (byID[old.id] ?? old) }
    // Colours follow the thing, biggest first, so they don't change when tiles swap.
    let colourAt = Dictionary(shown.sorted { weight($0.spec) > weight($1.spec) }.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { a, _ in a })
    let e = play.still ? 1 : 1 - pow(0.8, play.dt * 60)
    // Pointed-at tiles go last, so they lift over their neighbours; the one in hand goes over everything.
    for b in shown.sorted(by: { ($0.id == held?.id ? 1 : 0, $0.h) < ($1.id == held?.id ? 1 : 0, $1.h) }) {
      guard var tile = tiles[b.id] else { continue }
      tile.now = CGRect(x: mix(tile.now.minX, tile.target.minX, e), y: mix(tile.now.minY, tile.target.minY, e), width: mix(tile.now.width, tile.target.width, e), height: mix(tile.now.height, tile.target.height, e))
      tiles[b.id] = tile
      var base = tile.now.insetBy(dx: 2.5, dy: 2.5)
      let inHand = b.id == held?.id
      if inHand, let h = held { base.origin = CGPoint(x: h.x - h.dx - base.width / 2, y: h.y - h.dy - base.height / 2) }
      let k = (1 + 0.03 * b.h + (inHand ? 0.04 : 0)) * popScale(b, t) * (1 - b.g)
      let w = base.width * k, h = base.height * k
      let r = CGRect(x: base.midX - w / 2 - 2 * b.h + shake(b, t), y: base.midY - h / 2 - 3 * b.h, width: w, height: h)
      b.px = r.midX; b.py = r.midY; b.box = r; b.hitR = 0
      guard w > 2 && h > 2 else { continue }
      let stay = b.id == "more" ? sand : b.spec.lock ? skipped : color(d, colourAt[b.id] ?? 0), fill = fill(b, stay)
      g.saveGState(); g.setAlpha(b.al * (1 - b.g * 0.6))
      g.round(r, 6, fill)
      if b.spec.lock && b.id != "more" {
        g.setStrokeColor(Ink.ink.cg); g.setLineWidth(2); g.setLineDash(phase: 0, lengths: [6, 4])
        g.addPath(CGPath(roundedRect: r.insetBy(dx: 5, dy: 5), cornerWidth: 3, cornerHeight: 3, transform: nil)); g.strokePath(); g.setLineDash(phase: 0, lengths: [])
      }
      g.restoreGState()
      let small = tile.target.width < 120 || tile.target.height < 80
      let f = fit(b.spec.name, small ? 12.5 : 14.5, r.width - 20, 2)
      b.cut = f.cut
      let sub = b.id == "more" ? "" : b.spec.lock ? "Open, skipped" : (tile.target.height > 120 && !small ? b.spec.sub : "")
      labels.append(Label(x: r.minX + 10, y: r.minY + 8, lines: f.lines, size: f.size, gb: b.id == "more" ? (b.spec.gb > 0.0005 && b.spec.sub != "back" ? size(Int64(b.spec.gb * 1e9)) : "") : value(b.spec), ink: ink(on: fill), halo: nil,
                          icon: .none, alpha: b.al * (1 - b.g), left: true, w: r.width - 20, sub: sub, sizeY: r.maxY - 10, sizeSize: small ? 13 : 19))
    }
  }

  // MARK: - Words

  /// Draws every label. `g` is in page space. Called by the stage's top layer.
  static func drawLabels(_ g: CGContext) {
    for l in labels {
      g.saveGState(); g.setAlpha(l.alpha)
      if l.left {
        var y = l.y + l.size
        for line in l.lines { Scenes.text(g, line, l.x, y, size: l.size, weight: .heavy, color: l.ink, center: false, width: l.w); y += l.size * 1.18 }
        if !l.sub.isEmpty { Scenes.text(g, l.sub.uppercased(), l.x, y + 2, size: 9.5, weight: .semibold, mono: true, color: l.ink, center: false, width: l.w) }
        Scenes.text(g, l.gb, l.x, l.sizeY, size: l.sizeSize, weight: .bold, mono: true, color: l.ink, center: false, width: l.w)
      } else {
        let lineH = l.size * 1.16, iconH = iconSize(l), total = iconH + (iconH > 0 ? 6 : 0) + Double(l.lines.count) * lineH + (l.gb.isEmpty ? 0 : l.size * 1.1)
        let y = l.y - total / 2
        // A thin outline in the bubble's own colour under each word keeps it readable over the shine.
        var yy = y
        if iconH > 0 { drawIcon(g, l.icon, l.x, yy + iconH / 2, iconH, l.ink); yy += iconH + 6 }
        for line in l.lines { Scenes.text(g, line, l.x, yy + l.size, size: l.size, weight: .heavy, color: l.ink, width: 300, halo: l.halo); yy += lineH }
        if !l.gb.isEmpty { Scenes.text(g, l.gb, l.x, yy + l.size, size: l.size - 0.5, weight: .bold, mono: true, color: l.ink, width: 300, halo: l.halo) }
      }
      g.restoreGState()
    }
  }
  private static func iconSize(_ l: Label) -> Double { if case .none = l.icon { return 0 }; return l.size > 14 ? 34 : 26 }

  private static func drawIcon(_ g: CGContext, _ icon: Icon, _ x: Double, _ y: Double, _ s: Double, _ c: RGB) {
    g.saveGState(); g.setStrokeColor(c.cg); g.setLineWidth(2.2); g.setLineJoin(.round)
    switch icon {
    case .none: break
    case .folder:
      let w = s * 1.15, h = s * 0.82, r = CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h)
      g.beginPath(); g.move(to: CGPoint(x: r.minX, y: r.minY)); g.addLine(to: CGPoint(x: r.minX + w * 0.38, y: r.minY)); g.addLine(to: CGPoint(x: r.minX + w * 0.46, y: r.minY + h * 0.14))
      g.addLine(to: CGPoint(x: r.maxX, y: r.minY + h * 0.14)); g.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); g.addLine(to: CGPoint(x: r.minX, y: r.maxY)); g.closePath(); g.strokePath()
      g.move(to: CGPoint(x: r.minX, y: r.minY + h * 0.32)); g.addLine(to: CGPoint(x: r.maxX, y: r.minY + h * 0.32)); g.strokePath()
    case .doc(let ext):
      let w = s * 0.78, h = s, r = CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h), f = w * 0.3
      g.beginPath(); g.move(to: CGPoint(x: r.minX, y: r.minY)); g.addLine(to: CGPoint(x: r.maxX - f, y: r.minY)); g.addLine(to: CGPoint(x: r.maxX, y: r.minY + f))
      g.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); g.addLine(to: CGPoint(x: r.minX, y: r.maxY)); g.closePath(); g.strokePath()
      g.move(to: CGPoint(x: r.maxX - f, y: r.minY)); g.addLine(to: CGPoint(x: r.maxX - f, y: r.minY + f)); g.addLine(to: CGPoint(x: r.maxX, y: r.minY + f)); g.strokePath()
      if !ext.isEmpty { Scenes.text(g, ext, x, r.maxY - h * 0.18, size: ext.count > 3 ? s * 0.19 : s * 0.23, weight: .heavy, mono: true, color: c, width: w) }
    case .app(let letter):
      let r = CGRect(x: x - s / 2, y: y - s / 2, width: s, height: s)
      g.addPath(CGPath(roundedRect: r, cornerWidth: s * 0.24, cornerHeight: s * 0.24, transform: nil)); g.strokePath()
      Scenes.text(g, letter, x, y + s * 0.2, size: s * 0.5, weight: .black, color: c, width: s)
    }
    g.restoreGState()
  }

  /// Fits a name in at most `max` lines of `width`. Lines break at spaces, or just before - _ . so a real hyphen never
  /// looks like a broken word, and a file type never sits alone. Tries a point or two smaller first; if it still doesn't
  /// fit, the middle goes and the start, the end and the file type stay. `cut` says the whole name isn't shown.
  static func fit(_ name: String, _ size: Double, _ width: Double, _ max: Int) -> (lines: [String], size: Double, cut: Bool) {
    for k in 0...2 {
      let s = size - Double(k), f = fitAt(name, s, width, max)
      if !f.cut || k == 2 { return (f.lines, s, f.cut) }
    }
    return ([name], size, false)
  }
  private static func fitAt(_ name: String, _ size: Double, _ width: Double, _ max: Int) -> (lines: [String], cut: Bool) {
    let font = NSFont.systemFont(ofSize: size, weight: .heavy)
    func w(_ s: String) -> Double { (s as NSString).size(withAttributes: [.font: font]).width }
    if w(name) <= width { return ([name], false) }
    let ns = name as NSString, e = ns.pathExtension
    let ext = !e.isEmpty && e.count <= 6 && !e.contains(" ") ? "." + e : ""
    let base = String(name.dropLast(ext.count))
    func cutMiddle(_ s: String) -> String {
      if w(s + ext) <= width { return s + ext }
      var l = Array(s.prefix(Int((Double(s.count) * 0.55).rounded(.up)))), r = Array(s.dropFirst(l.count))
      var n = 0
      while n < 400 && w(String(l).trimmingCharacters(in: .whitespaces) + "…" + String(r) + ext) > width && (!l.isEmpty || !r.isEmpty) {
        if l.count >= r.count && !l.isEmpty { l.removeLast() } else { r.removeFirst() }
        n += 1
      }
      return String(l).trimmingCharacters(in: .whitespaces) + "…" + String(r).trimmingCharacters(in: .whitespaces) + ext
    }
    if max == 1 { return ([cutMiddle(base)], true) }
    // Pieces: words, and runs that start with - _ or .
    var toks: [String] = [], cur = ""
    for ch in base {
      if ch == " " { cur.append(ch); toks.append(cur); cur = ""; continue }
      if "-_.".contains(ch) && !cur.isEmpty && cur.last != " " { toks.append(cur); cur = "" }
      cur.append(ch)
    }
    if !cur.isEmpty { toks.append(cur) }
    var l1 = "", i = 0
    while i < toks.count && w((l1 + toks[i]).trimmingCharacters(in: .whitespaces)) <= width { l1 += toks[i]; i += 1 }
    if l1.isEmpty { return ([cutMiddle(base)], true) }
    if i == toks.count && i > 1 { i -= 1; l1 = toks[0..<i].joined() }
    let rest = toks[i...].joined().trimmingCharacters(in: .whitespaces)
    if w(rest + ext) <= width { return ([l1.trimmingCharacters(in: .whitespaces), rest + ext], false) }
    return ([l1.trimmingCharacters(in: .whitespaces), cutMiddle(rest)], true)
  }
}
