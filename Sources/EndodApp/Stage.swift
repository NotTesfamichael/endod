import EndodCore
import SwiftUI

/// Window state the views watch: what the pointer is on, and whether the page card is out.
@MainActor @Observable final class Show {
  struct Tip: Equatable { var at: CGPoint; var name: String; var value: String }
  var hot: String?
  var tip: Tip?
  /// Counts clicks on "more", so the stage redraws even while it isn't moving.
  var turns = 0
  var cardOn = false
}

extension Model {
  /// Caches in the open group, the ones you can choose first.
  var cacheList: [Item] { items(.caches).filter { $0.group == cacheGroup }.sorted { ($0.selectable ? 1 : 0, $0.bytes) > ($1.selectable ? 1 : 0, $1.bytes) } }
  var fileList: [Item] { items(.files).filter { $0.group == fileTab } }
  var appList: [Item] {
    items(.apps).filter { $0.group == appTab && (appWord.isEmpty || ($0.name + $0.detail).localizedCaseInsensitiveContains(appWord)) }
      .sorted { appSort == "name" ? $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending : appSort == "age" ? $0.months > $1.months : $0.bytes > $1.bytes }
  }
  /// Everything chosen on the pages that free space. The Overview cleans this.
  var everywhere: [Item] {
    [EndodCore.Section.caches, .projects, .files, .apps].flatMap { items($0) }.filter { selected.contains($0.id) && $0.selectable }.map(chosen)
  }
  /// What the main button of this page would clean.
  var ready: [Item] { page == .overview ? everywhere : picked }
}

struct Stage: View {
  @Environment(Model.self) private var model
  @Environment(Show.self) private var show
  @Environment(\.moving) private var moving
  /// A press on the stage: where it started, and whether it became a drag.
  @State private var pressAt: CGPoint?
  @State private var dragged = false

  var body: some View {
    let page = model.page, d = page.dress, play = Play.shared
    let specs = Scenes.specs(model, page), cloths = page == .overview ? Scenes.cloths(model) : [:]
    let focus: String? = switch model.info { case .item(let id): id; case .ai(let id): "ai:" + id; case .tweak(let id): "tweak:" + id; case .startup(let id): "group:" + id; case .check(let id): "check:" + id; case .entry(let id): "entry:" + id; case .autopilot(let j): "job:" + j.rawValue; default: nil }
    let hot = show.hot
    let _ = show.turns
    ZStack(alignment: .topLeading) {
      TimelineView(.animation(minimumInterval: 1.0 / 60, paused: !moving)) { tl in
       ZStack {
        Canvas { c, _ in
          play.advance(tl.date.timeIntervalSinceReferenceDate)
          let list = play.list(specs)
          for (n, b) in list.enumerated() { play.step(b, n, hot: b.id == hot || b.id == focus, dim: focus != nil && b.id != focus && page != .map) }
          play.loading = Set(Scenes.hang.filter { model.pending($0) })
          var clothBits: [Page: [Bit]] = [:]
          for (p, l) in cloths { clothBits[p] = l.enumerated().map { n, s in let b = play.bit(s); play.step(b, n, hot: false, dim: false); return b } }
          if page == .overview, play.drag != 0 { stir(play) }
          c.withCGContext { g in Scenes.draw(g, page: page, list: list, cloths: clothBits, d: d, play: play, hot: hot, busy: model.sheet == .cleaning) }
        }
        // Every shape gets an ink outline and a hard shadow.
        .shadow(color: d.edge.color, radius: 0, x: 2, y: 0).shadow(color: d.edge.color, radius: 0, x: -2, y: 0)
        .shadow(color: d.edge.color, radius: 0, x: 0, y: 2).shadow(color: d.edge.color, radius: 0, x: 0, y: -2)
        .shadow(color: d.edge.color, radius: 0, x: 5, y: 5)
        // Yarn threads stay thin, so they go on top without the outline.
        Canvas { c, _ in
          // Reading the frame's date makes this layer redraw every frame, like the one under it.
          _ = tl.date
          if Looks.on(page) {
            c.withCGContext { g in g.translateBy(x: -216, y: 0); Scenes.pageSpace(g); Looks.drawLabels(g) }
            return
          }
          guard page == .overview else { return }
          let t = play.still ? 0 : play.t
          c.withCGContext { g in
            g.translateBy(x: -216, y: 0); g.setLineCap(.round)
            for th in play.threads {
              let a = th.a, b = th.b, sag = sin(t * 3 + th.k) * 6
              let path = CGMutablePath()
              path.move(to: a)
              path.addCurve(to: b, control1: CGPoint(x: a.x + (b.x - a.x) * 0.2, y: a.y + (b.y - a.y) * 0.5 + sag), control2: CGPoint(x: b.x - sag, y: b.y - 30))
              g.addPath(path); g.setStrokeColor(Ink.ink.cg.copy(alpha: 0.45)!); g.setLineWidth(2.6); g.strokePath()
              g.addPath(path); g.setStrokeColor(th.c.cg); g.setLineWidth(1.4); g.strokePath()
            }
          }
        }
       }
      }
      .allowsHitTesting(false)
      Heading().allowsHitTesting(false)
      if let tip = show.tip { TipView(tip: tip).allowsHitTesting(false) }
    }
    .frame(width: 560, height: 716, alignment: .topLeading).background(d.bg.color).clipped()
    .contentShape(.rect)
    .onContinuousHover(coordinateSpace: .named("win")) { phase in
      switch phase {
      case .active(let p): hover(p, specs)
      case .ended: show.hot = nil; show.tip = nil
      }
    }
    // A press that moves picks a bubble or block up; one that doesn't is a click.
    .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("win"))
      .onChanged { v in
        if pressAt == nil { pressAt = v.startLocation; dragged = false }
        let page = model.page
        guard Looks.on(page), model.sheet == nil, hypot(v.translation.width, v.translation.height) > 5 else { return }
        if !dragged {
          dragged = true
          if let b = Scenes.hit(Play.shared.lastList, v.startLocation) { Looks.pick(b, at: Scenes.toScene(v.startLocation), page: page); show.tip = nil }
        }
        Looks.move(to: Scenes.toScene(v.location))
      }
      .onEnded { v in
        if dragged { Looks.drop(at: Scenes.toScene(v.location)) } else { tap(v.location) }
        pressAt = nil; dragged = false
      })
    .pointer(show.hot != nil || Looks.dragging ? .hand : .arrow)
    .accessibilityElement().accessibilityLabel(page.name).accessibilityHint("A picture of this page. Every row on the right does the same.")
  }

  /// Moving the pointer across a cloth makes it swing.
  private func stir(_ play: Play) {
    for c in Scenes.hang.compactMap({ play.cloths[$0.rawValue] }) {
      let x = play.mouse.x - c.x, d = (play.mouse.y - Scenes.OVY) / max(1, c.len)
      if x > 0 && x < Scenes.OVW && d > 0 && d < 1.05 { let f = cl(play.drag, -16, 16); c.va += f * 0.05 * d; c.vb += f * 0.03 * (1 - d) }
    }
  }
  private func overCloth(_ p: CGPoint) -> Page? {
    let play = Play.shared
    return Scenes.hang.first { pg in guard let c = play.cloths[pg.rawValue] else { return false }; return p.x > c.x - 4 && p.x < c.x + Scenes.OVW + 4 && p.y > Scenes.OVY - 8 && p.y < Scenes.OVY + c.len + 18 }
  }

  private func hover(_ p: CGPoint, _ specs: [Spec]) {
    let play = Play.shared
    play.drag = p.x - play.mouse.x; play.mouse = p
    guard model.page != .overview else {
      let over = overCloth(p), id = over.map { "cloth:" + $0.rawValue }
      if show.hot != id {
        show.hot = id
        if let over, let c = play.cloths[over.rawValue] { show.tip = Show.Tip(at: CGPoint(x: c.x + Scenes.OVW / 2, y: Scenes.OVY + c.len + 30), name: over.short, value: Panel.value(model, over)) } else { show.tip = nil }
      }
      return
    }
    let list = play.lastList, b = Scenes.hit(list, p)
    if show.hot != b?.id {
      show.hot = b?.id
      // Bubbles and Blocks print every name, so the label only shows when a name had to be shortened.
      if let b, let x = b.px, Looks.on(model.page) ? b.cut : model.page != .map {
        let at = Scenes.toWin(x, b.py), s = b.spec
        let value = s.sized ? size(Int64(s.gb * 1e9)) : s.sw ? (s.on ? "on" : "off") : s.sel && !s.ok ? "fix" : ""
        show.tip = Show.Tip(at: CGPoint(x: at.x, y: at.y - 18), name: s.name, value: value)
      } else { show.tip = nil }
    }
  }

  private func tap(_ p: CGPoint) {
    guard model.sheet == nil else { return }
    if model.page == .overview { if let pg = overCloth(p) { model.go(pg) }; return }
    if Looks.on(model.page), Looks.hitMore(Scenes.toScene(p)) { Looks.turn(model.page); Sound.blip(300, 0.08, 600); return }
    guard let b = Scenes.hit(Play.shared.lastList, p) else { return }
    act(model, b.spec, box: b.box)
  }
}

/// Does what clicking a thing on the stage, or its row, does.
@MainActor func act(_ model: Model, _ s: Spec, box: CGRect? = nil) {
  switch s.act {
  case .item(let id):
    guard let i = model.item(id) else { return }
    if i.selectable { let on = !model.selected.contains(id); model.toggle(i); Sound.blip(on ? 660 : 330, 0.05, on ? 990 : 220) } else {
      Play.shared.bits[id]?.nopeT = Play.shared.t
      model.show(.item(id))
    }
  case .dir(let path):
    Play.shared.mapZoom = (box, 0)
    Sound.blip(300, 0.12, 900, 0.025, square: false)
    withAnimation(.smoothly) { model.mapPath = path; model.info = nil }
  case .ai(let id):
    if model.aiDraft.contains(id) { model.aiDraft.remove(id) } else { model.aiDraft.insert(id) }
    Sound.blip(model.aiDraft.contains(id) ? 400 : 520, 0.07, model.aiDraft.contains(id) ? 240 : 780)
  case .model: model.show(.ai(Intelligence.features.first?.id ?? ""))
  case .tweak(let id): if let t = Tweaks.find(id) { let on = !model.isOn(t); model.set(t, on); Sound.blip(on ? 520 : 400, 0.07, on ? 780 : 240) }
  case .startup(let id): if let g = model.groups.first(where: { $0.id == id }) { model.set(g, !g.enabled); Sound.blip(g.enabled ? 400 : 520, 0.07) }
  case .check(let id): model.show(.check(id))
  case .job(let j): let on = !model.jobsOn.contains(j); model.set(j, on); Sound.blip(on ? 520 : 400, 0.07, on ? 780 : 240)
  case .entry(let id): model.show(.entry(id))
  case .none: break
  }
}

extension Play {
  /// The things on the page, in order. Things that are being removed stay until their animation ends.
  func list(_ specs: [Spec]) -> [Bit] {
    var out = specs.map(bit)
    let ids = Set(specs.map(\.id))
    for (n, b) in lastList.enumerated() where !ids.contains(b.id) && b.gone && b.g < 1 { out.insert(b, at: min(n, out.count)) }
    lastList = out
    return out
  }
}

/// The big title and the round badge.
struct Heading: View {
  @Environment(Model.self) private var model
  var body: some View {
    let p = model.page, d = p.dress, (title, n, word, calm) = heading()
    ZStack(alignment: .topLeading) {
      Text(title.uppercased()).font(.disp(title.count > 14 && p != .overview ? 46 : 64)).foregroundStyle(d.ink.color)
        // One line always; long titles shrink rather than wrap into the drawing below.
        .lineLimit(1).minimumScaleFactor(0.45).frame(width: n > 0 ? 400 : 510, alignment: .leading).padding(.leading, 22).padding(.top, 22)
        .contentTransition(.numericText()).animation(.smoothly, value: title)
      if n > 0 {
        VStack(spacing: 0) {
          Text("\(n)").font(.disp(38)).contentTransition(.numericText())
          Text.label(word, 9.5)
        }
        .foregroundStyle(Ink.ink.color).frame(width: 90, height: 90).background(Circle().fill((calm ? Ink.paper3 : Ink.go).color))
        .overlay { Circle().strokeBorder(Ink.ink.color, lineWidth: 3) }.background { Circle().fill(d.edge.color).offset(x: 3, y: 3) }
        .frame(maxWidth: .infinity, alignment: .trailing).padding(.trailing, 20).padding(.top, 18)
        .transition(.scale.combined(with: .opacity)).animation(.bouncy, value: n)
      }
    }
  }
  private func heading() -> (String, Int, String, Bool) {
    let m = model
    switch m.page {
    case .overview:
      if m.phase == .scanning { return ("Reading your disk", 0, "", false) }
      if m.phase == .idle { return ("What can go?", 0, "", false) }
      let l = m.everywhere
      return l.isEmpty ? ("All clean", 0, "", false) : ("\(size(m.bytes(l))) can go", l.count, plural(l.count, "item").split(separator: " ").last.map(String.init) ?? "items", false)
    case .map:
      let (dirs, items) = m.map()
      return (m.mapPath == home ? "Disk map" : m.mapPath.fileName, dirs.count + items.count, "places", true)
    case .caches, .projects, .files, .apps:
      return (m.page.short, m.picked.count, "chosen", false)
    case .guardian:
      let bad = m.checks.filter { $0.good == false }.count
      return (m.page.short, bad, "to fix", false)
    case .history: return (m.page.short, m.entries.filter(\.canUndo).count, "to undo", true)
    case .ai: return (m.page.short, Intelligence.features.count - m.aiDraft.count, "are on", true)
    case .startup: return (m.page.short, m.groups.filter(\.enabled).count, "are on", true)
    case .tweaks: return (m.page.short, Tweaks.all.filter(m.isOn).count, "are on", true)
    case .autopilot: return (m.page.short, m.jobsOn.count, "are on", true)
    }
  }
}

/// The label under the pointer.
struct TipView: View {
  let tip: Show.Tip
  var body: some View {
    (Text(tip.name).font(.system(size: 13, weight: .semibold)) + Text(tip.value.isEmpty ? "" : "  " + tip.value).font(.mono(11.5)).foregroundColor(Ink.gold.color))
      .foregroundStyle(Ink.paper.color).padding(.horizontal, 10).padding(.vertical, 6).background(Ink.ink.color).fixedSize()
      .position(x: min(max(tip.at.x - 216, 90), 470), y: min(max(tip.at.y + 14, 120), 680))
  }
}
