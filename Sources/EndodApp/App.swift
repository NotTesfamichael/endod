import EndodCore
import SwiftUI

@main struct EndodApp: App {
  @State private var model = Model()
  @AppStorage("menuBar") private var menuBar = false
  @AppStorage("macPointer") private var macPointer = false
  @AppStorage("look") private var look = Look.bubbles.rawValue
  @NSApplicationDelegateAdaptor private var delegate: Delegate

  var body: some Scene {
    Window("Endod", id: "main") { Root().environment(model).environment(Show.shared) }
      .windowStyle(.hiddenTitleBar).windowResizability(.contentSize)
      .commands {
        CommandGroup(replacing: .newItem) {}
        CommandGroup(after: .appInfo) {
          Button("Install the endod Command…") { installCommand() }
          Toggle("Use the macOS Pointer", isOn: $macPointer)
        }
        CommandGroup(before: .toolbar) {
          Picker("Look", selection: Binding(get: { look }, set: { look = $0; Play.shared.look = Look(rawValue: $0) ?? .bubbles })) {
            ForEach(Look.allCases) { Text($0.name).tag($0.rawValue) }
          }
          Button("Put Bubbles and Blocks Back") { Looks.resetPlaces() }
          Divider()
        }
        CommandGroup(replacing: .help) {
          Button("Show the Tour") { UserDefaults.standard.set(false, forKey: "welcomed") }
          Divider()
          Link("Report an Issue…", destination: Owner.issues)
          Link("Endod on GitHub", destination: Owner.repo)
          Link("Made by \(Owner.handle)", destination: Owner.profile)
        }
        CommandMenu("Go") {
          ForEach(Array(Page.allCases.prefix(9).enumerated()), id: \.offset) { i, page in
            Button(page.name) { model.go(page) }.keyboardShortcut(KeyEquivalent(Character("\(i + 1)")))
          }
          ForEach(Page.allCases.suffix(3)) { page in Button(page.name) { model.go(page) } }
          Divider()
          Button("Search") { model.searching = true }.keyboardShortcut("k")
          Button("Scan") { model.go(.overview); model.scan() }.keyboardShortcut("r")
          Button("Review Selection") { model.review(model.ready) }.keyboardShortcut(.return)
        }
      }
    MenuBarExtra(isInserted: $menuBar) { MenuBar().environment(model) } label: { Text("\(Int(Double(model.free) / 1e9)) GB") }
      .menuBarExtraStyle(.window)
  }

  private func installCommand() {
    let tool = model.tool
    Task.detached {
      let problem = CommandTool.install(tool)
      await MainActor.run { model.say(problem ?? "Installed. Open Terminal and type endod.") }
    }
  }
}

final class Delegate: NSObject, NSApplicationDelegate {
  func applicationDidFinishLaunching(_ note: Notification) { NSApp.setActivationPolicy(.regular); NSApp.activate() }
  func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { !UserDefaults.standard.bool(forKey: "menuBar") }
}

extension Show { static let shared = Show() }

/// Who made Endod. Shown in the sidebar, the Help menu and the About window.
enum Owner {
  static let handle = "@NotTesfamichael"
  static let profile = URL(string: "https://github.com/NotTesfamichael")!
  static let repo = URL(string: "https://github.com/NotTesfamichael/endod")!
  static let issues = URL(string: "https://github.com/NotTesfamichael/endod/issues")!
}

struct Root: View {
  static let window = CGSize(width: 1200, height: 760)
  @Environment(Model.self) private var model
  @Environment(Show.self) private var show
  @Environment(\.accessibilityReduceMotion) private var still
  @State private var visible = true
  @State private var front = true
  @State private var shakes = 0
  @State private var hold = false
  @State private var seen = 0
  @AppStorage("welcomed") private var welcomed = false

  var body: some View {
    let moving = visible && front && !still
    ZStack(alignment: .topLeading) {
      HStack(spacing: 0) {
        Sidebar()
        VStack(spacing: 0) {
          HStack(spacing: 0) { Stage(); Ink.ink.color.frame(width: 3); Panel() }
          Footer()
        }
      }
      .allowsHitTesting(model.sheet != .cleaning || true)
      Effects().allowsHitTesting(false)
      if show.cardOn && model.sheet == nil && !model.searching { PageCard() }
      if let t = model.toast { ToastView(toast: t) }
      if let s = model.sheet, s != .cleaning, !hold { Dialog(sheet: s) }
      if model.searching { Search() }
      if !welcomed && model.sheet == nil && !model.searching { Welcome() }
    }
    .font(.system(size: 14)).foregroundStyle(Ink.ink.color).pointer(.arrow)
    .coordinateSpace(.named("win"))
    .onContinuousHover(coordinateSpace: .named("win")) { phase in
      if case .active(let p) = phase { Play.shared.pointer = p; Play.shared.pointerAt = Date.timeIntervalSinceReferenceDate }
    }
    .keyframeAnimator(initialValue: CGSize.zero, trigger: shakes) { content, v in content.offset(v) } keyframes: { _ in
      KeyframeTrack(\.width) { LinearKeyframe(9, duration: 0.06); LinearKeyframe(-6.3, duration: 0.06); LinearKeyframe(3.6, duration: 0.06); LinearKeyframe(0, duration: 0.06) }
      KeyframeTrack(\.height) { LinearKeyframe(3.6, duration: 0.06); LinearKeyframe(-2.7, duration: 0.06); LinearKeyframe(1.8, duration: 0.06); LinearKeyframe(0, duration: 0.06) }
    }
    // One fixed size, so every column has a known width and nothing can collide.
    .frame(width: Root.window.width, height: Root.window.height).background(Ink.ink.color).ignoresSafeArea()
    .frame(width: Root.window.width, height: Root.window.height - 28)
    .environment(\.moving, moving).environment(\.dress, model.page.dress)
    .preferredColorScheme(.light)
    #if SHOTS
    .task { Shots.run(model) }
    #endif
    .onAppear { Play.shared.still = still; Sound.on = UserDefaults.standard.object(forKey: "sound") as? Bool ?? true }
    .onChange(of: still) { _, v in Play.shared.still = v }
    .onChange(of: model.page) { old, new in arrive(old, new) }
    .onChange(of: model.phase) { _, new in
      if new == .scanning { for c in Play.shared.cloths.values { c.knit = 0; c.ghost = 0; c.dye = 0 }; Sound.blip(200, 0.4, 800, 0.02, square: false) }
      if new == .done { Sound.blip(784, 0.1); Sound.blip(1046, 0.16, 1046, 0.03, after: 0.1) }
    }
    .onChange(of: model.job?.lines.count ?? 0) { _, n in cleaned(n) }
    .onChange(of: model.sheet) { old, new in finished(old, new) }
    .onChange(of: model.searching) { _, on in if on { clearCard() } }
    .onReceive(NotificationCenter.default.publisher(for: .shake)) { _ in shakes += 1 }
    .onReceive(NotificationCenter.default.publisher(for: NSWindow.didChangeOcclusionStateNotification)) { note in
      if let w = note.object as? NSWindow, w.identifier?.rawValue.contains("main") == true { visible = w.occlusionState.contains(.visible) }
    }
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in front = true; model.refresh() }
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in front = model.phase == .scanning || model.sheet == .cleaning }
    .onExitCommand {
      withAnimation(.smoothly) {
        if model.searching { model.searching = false }
        else if case .cleaning = model.sheet {}
        else if model.sheet != nil { model.sheet = nil }
        else if model.info != nil { model.info = nil }
        else if model.page == .map && model.mapPath != home { Sound.blip(900, 0.12, 300, 0.025, square: false); model.mapPath = model.mapPath.folder }
        else { model.go(.overview) }
      }
    }
  }

  /// A new page: the hero hops there and the picture is simply there. No page card, no entrance.
  private func arrive(_ old: Page, _ new: Page) {
    let play = Play.shared
    play.pageAt = play.t; play.page = new; play.mapZoom = nil
    show.hot = nil; show.tip = nil
    for b in play.bits.values { b.grow = 1 }
    play.hopTo(new)
  }

  /// One more thing is done: coins fly to the meter and its size pops up.
  private func cleaned(_ n: Int) {
    guard let job = model.job, n > seen, n <= job.lines.count else { seen = n; return }
    let play = Play.shared
    for k in seen..<n {
      let line = job.lines[k], gb = Double(line.bytes) / 1e9
      let b = play.bits[line.id] ?? play.bits["dir:" + line.id]
      let at: CGPoint = b?.px.map { model.page == .overview ? CGPoint(x: $0, y: b!.py) : Scenes.toWin($0, b!.py) } ?? CGPoint(x: 496, y: 360)
      guard line.outcome.good else { play.pop("Skipped", at.x, at.y, "it stayed"); continue }
      if job.dry { b?.tug = 1; play.pop(size(line.bytes), at.x, at.y, "would go"); Sound.blip(500, 0.06) }
      else {
        b?.gone = true; play.freed += gb; play.coins(at.x, at.y, gb)
        play.pop("+" + size(line.bytes), at.x, at.y, k > 0 ? "Combo ×\(k + 1)" : "")
        Sound.blip(660 * pow(2, Double(k) / 12), 0.07, 990 * pow(2, Double(k) / 12), 0.035)
      }
    }
    seen = n
  }

  /// A dialog or search is opening: the page card leaves at once instead of falling behind it.
  private func clearCard() {
    Play.shared.card.on = false; Play.shared.card.held = nil
    show.cardOn = false
  }

  /// The clean is over: a stamp, confetti and a shake, then the receipt.
  private func finished(_ old: Model.Sheet?, _ new: Model.Sheet?) {
    if new != nil { clearCard() }
    if new == .cleaning { seen = 0; front = true }
    if old == .cleaning { front = NSApp.isActive }
    guard old == .cleaning, case .receipt(let r) = new, !r.dry, r.lines.contains(where: \.outcome.good), !still else { return }
    let play = Play.shared
    play.cheer = 2.4; Sound.tune(); play.confetti(496, 330); play.stamp = (r.lines.count < (model.job?.items.count ?? 0) ? "Nice!" : "Clean!", play.t); play.doShake()
    hold = true
    Task { try? await Task.sleep(for: .seconds(1.3)); withAnimation(.smoothly) { hold = false } }
  }
}

extension Notification.Name { static let shake = Notification.Name("endod.shake") }

// MARK: - Sidebar

struct Sidebar: View {
  @Environment(Model.self) private var model
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Color.clear.frame(height: 26)
      Button { model.go(.overview) } label: {
        HStack(spacing: 9) {
          CatLogo().frame(width: 52, height: 42)
          VStack(alignment: .leading, spacing: 3) { Text("ENDOD").font(.disp(30)); Text("እንዶድ").font(.system(size: 12)).foregroundStyle(Ink.soft.color) }
        }.padding(EdgeInsets(top: 4, leading: 14, bottom: 10, trailing: 14)).contentShape(.rect)
      }.buttonStyle(Plain()).accessibilityLabel("Overview")
      Button { model.searching = true } label: {
        HStack(spacing: 8) { Image(systemName: "magnifyingglass").font(.system(size: 13, weight: .bold)); Text("Search").fontWeight(.medium); Spacer(); Text("⌘K").font(.mono(10.5)).padding(.horizontal, 4).overlay { Rectangle().strokeBorder(lineWidth: 1.5) }.opacity(0.8) }
          .foregroundStyle(Ink.soft.color).padding(.horizontal, 9).frame(height: 32).background(Ink.paper3.color).overlay { Rectangle().strokeBorder(Ink.ink.color, lineWidth: 3) }
          .background { Ink.ink.color.offset(x: 2, y: 2) }.contentShape(.rect)
      }.buttonStyle(Press()).padding(.horizontal, 10).padding(.bottom, 6)
      ForEach(Page.groups, id: \.1) { title, pages in
        if let title { Text.label(title, 10).foregroundStyle(Ink.soft.color).padding(EdgeInsets(top: 10, leading: 18, bottom: 4, trailing: 0)) }
        ForEach(pages) { NavRow(page: $0) }
      }
      Spacer(minLength: 8)
      Meter()
    }
    .frame(width: 216, height: 760, alignment: .topLeading).background(Ink.paper2.color)
    .overlay(alignment: .trailing) { Ink.ink.color.frame(width: 3) }
    .background(WindowDrag())
  }
}

struct NavRow: View {
  @Environment(Model.self) private var model
  let page: Page
  @State private var over = false
  var body: some View {
    let on = model.page == page
    Button { model.go(page) } label: {
      HStack(spacing: 8) {
        Image(systemName: page.symbol).font(.system(size: 13, weight: .bold)).frame(width: 18)
        Text(page.short).font(.system(size: 13.5, weight: .medium)).lineLimit(1)
        Spacer(minLength: 2)
        Text(Panel.value(model, page)).font(.mono(10.5)).foregroundStyle((on ? Ink.desk : Ink.soft).color).lineLimit(1)
      }
      .padding(.leading, 9).padding(.trailing, 9).frame(height: 30)
      .foregroundStyle((on ? Ink.paper : Ink.ink).color).background(on ? Ink.ink.color : over ? Ink.paper3.color : .clear).contentShape(.rect)
    }
    .buttonStyle(Plain()).padding(.horizontal, 8).onHover { over = $0 }
    .accessibilityAddTraits(on ? .isSelected : [])
    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named("win")).minY } action: { y in
      Play.shared.rowY[page] = y - 5
      if Play.shared.row == page && Play.shared.hop == nil { Play.shared.heroY = y - 5 }
    }
  }
}

/// How full the disk is, in 24 cells. Green cells are space this session got back.
struct Meter: View {
  @Environment(Model.self) private var model
  @Environment(\.moving) private var moving
  var body: some View {
    let total = Double(max(1, model.total)), used = Int(((total - Double(model.free)) / total * 24).rounded()), gain = Play.shared.freed > 0 ? Int((Play.shared.freed * 1e9 / total * 24 + 0.5).rounded()) : 0
    VStack(alignment: .leading, spacing: 8) {
      HStack(alignment: .firstTextBaseline) { Text("\(size(model.free)) free").fontWeight(.bold).monospacedDigit().contentTransition(.numericText()); Spacer(); Text.label("of \(size(model.total))", 10) }
      TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !moving)) { _ in
        let bump = Play.shared.t - Play.shared.bumpAt < 0.25
        HStack(spacing: 2) {
          ForEach(0..<24, id: \.self) { k in
            (k < max(0, used - gain) ? Ink.ink : k < used ? Ink.forest : Ink.paper3).color.frame(height: 13).overlay { Rectangle().strokeBorder(Ink.ink.color, lineWidth: 2) }
          }
        }.scaleEffect(bump ? 1.06 : 1)
      }
      Text(model.dry ? "Dry run is on. Nothing gets removed." : "Real cleaning is on.").font(.system(size: 11)).foregroundStyle(Ink.soft.color)
      // Who made Endod, and where to find them. Opens in the browser; Endod itself never goes online.
      Link(destination: Owner.profile) { Text("Made by ") + Text(Owner.handle).fontWeight(.bold).underline() }
        .font(.system(size: 11)).foregroundStyle(Ink.soft.color).help("Open \(Owner.handle) on GitHub to say hello or report a problem.").pointer(.hand)
    }
    .padding(EdgeInsets(top: 12, leading: 16, bottom: 14, trailing: 16)).overlay(alignment: .top) { Ink.ink.color.frame(height: 3) }
  }
}

/// The cat. She hops down the sidebar to the page you open, and watches your pointer.
struct Hero: View {
  @Environment(Model.self) private var model
  @Environment(\.moving) private var moving
  var body: some View {
    TimelineView(.animation(minimumInterval: 1.0 / 60, paused: !moving)) { tl in
      let play = Play.shared
      let _ = play.advance(tl.date.timeIntervalSinceReferenceDate)
      let (y, sq) = play.heroAt()
      let joy = play.cheer > 0 || (model.sheet == .cleaning && model.job?.dry == false)
      let jump = joy && !play.still ? -abs(sin(play.t * 9)) * 9 : 0
      let hx = 5 + 17.0, hy = y + jump + 20, m = play.pointer, a = atan2(m.y - hy, m.x - hx), d = min(1.5, hypot(m.x - hx, m.y - hy) / 60)
      Cat(joy: joy, look: CGPoint(x: cos(a) * min(1, d), y: sin(a) * min(1, d)), blink: play.t.truncatingRemainder(dividingBy: 3.4) < 0.12, t: play.still ? 0 : play.t, onInk: true)
        .frame(width: 34, height: 38).scaleEffect(x: 2 - sq, y: sq, anchor: .bottom).offset(x: 5, y: y + jump)
    }
    .allowsHitTesting(false).accessibilityHidden(true)
  }
}

extension Play {
  func hopTo(_ page: Page) {
    let order = Page.groups.flatMap(\.1)
    guard let a = order.firstIndex(of: row), let b = order.firstIndex(of: page), a != b else { row = page; return }
    let dir = b > a ? 1 : -1
    var stops = stride(from: a + dir, through: b, by: dir).map { order[$0] }
    if stops.count > 4 { let k = Int((Double(stops.count) / 4).rounded(.up)); stops = stops.enumerated().filter { $0.offset % k == 0 || $0.offset == stops.count - 1 }.map(\.element) }
    hops = stops.compactMap { rowY[$0] }
    row = page
    if still { heroY = rowY[page] ?? heroY; hops = []; hop = nil }
  }
  /// Where the hero is now, and how squashed.
  func heroAt() -> (Double, Double) {
    if hop == nil, !hops.isEmpty {
      hop = (heroY, hops.removeFirst(), t)
      Sound.blip(330 + Double(4 - hops.count) * 90, 0.05, 520 + Double(4 - hops.count) * 90)
    }
    var y = heroY - (jolt > 0 ? sin(jolt / 0.35 * .pi) * 10 : 0), sq = 1.0
    if let h = hop {
      let u = cl((t - h.t0) / 0.15)
      y = mix(h.from, h.to, u) - sin(u * .pi) * 22; sq = u < 0.12 || u > 0.92 ? 0.82 : 1.08
      if u >= 1 { heroY = h.to; hop = nil }
    }
    return (y, sq)
  }
}

/// Endod's cat, peeking up over the edge: black, with big round eyes, a heart nose and long whiskers.
/// Her eyes follow `look` (-1...1), she blinks, and now and then flicks an ear or twitches her whiskers (driven by `t`).
/// When `joy` is on her eyes close into happy arcs.
struct Cat: View {
  var joy = false
  var look = CGPoint.zero
  var blink = false
  var t = 0.0
  /// On ink, she's drawn light with dark eyes, so she shows.
  var onInk = false
  var body: some View {
    Canvas { c, s in
      // Her drawing is 320 by 260, from (40, 20). Fit it to the width, sitting on the bottom.
      let k = min(s.width / 320, s.height / 260)
      c.translateBy(x: (s.width - 320 * k) / 2, y: s.height - 260 * k)
      c.scaleBy(x: k, y: k); c.translateBy(x: -40, y: -20)
      CatShape.draw(into: c, k: k, joy: joy, look: look, blink: blink, t: t, fur: onInk ? Ink.paper3.color : Ink.ink.color, eye: onInk ? Ink.ink.color : Ink.paper3.color)
    }
    .accessibilityHidden(true)
  }
}

/// The parts of the cat, as paths in her own 400 by 300 space.
enum CatShape {
  static func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
  static let head = Path { b in
    b.move(to: p(72, 214)); b.addCurve(to: p(200, 62), control1: p(66, 150), control2: p(96, 64))
    b.addCurve(to: p(328, 214), control1: p(304, 64), control2: p(334, 150)); b.closeSubpath()
  }
  static func ear(_ side: Double) -> Path {
    // side -1 is her left (our left), 1 the other; mirrored about x = 200.
    func q(_ x: Double, _ y: Double) -> CGPoint { p(200 + (x - 200) * -side, y) }
    return Path { b in
      b.move(to: q(70, 214)); b.addCurve(to: q(92, 88), control1: q(64, 160), control2: q(70, 118))
      b.addLine(to: q(106, 26)); b.addCurve(to: q(121, 22), control1: q(108, 18), control2: q(116, 17))
      b.addLine(to: q(170, 66)); b.closeSubpath()
    }
  }
  static func earFur(_ side: Double) -> Path {
    func q(_ x: Double, _ y: Double) -> CGPoint { p(200 + (x - 200) * -side, y) }
    return Path { b in
      for (y, w, l) in [(74.0, 8.0, 18.0), (88, 10, 22), (102, 10, 18)] {
        b.move(to: q(106 - (y - 74) * 0.3, y)); b.addQuadCurve(to: q(106 - (y - 74) * 0.3 + l, y + 4), control: q(106 - (y - 74) * 0.3 + w, y - 2))
      }
    }
  }
  static let fringe = Path { b in
    for i in 0...34 {
      let x = 128 + Double(i) * 4.3, top = 62 + pow((x - 200) / 72, 2) * 12
      let h = 5 + Double((i * 7) % 5) * 1.6, lean = Double((i * 13) % 7 - 3) * 0.7
      b.move(to: p(x, top + 4)); b.addLine(to: p(x + lean, top + 4 - h))
    }
  }
  static let nose = Path { b in
    b.move(to: p(200, 226)); b.addCurve(to: p(184, 196), control1: p(190, 216), control2: p(178, 206))
    b.addCurve(to: p(200, 197), control1: p(189, 188), control2: p(198, 190))
    b.addCurve(to: p(216, 196), control1: p(202, 190), control2: p(211, 188))
    b.addCurve(to: p(200, 226), control1: p(222, 206), control2: p(210, 216)); b.closeSubpath()
  }
  static let mouth = Path { b in
    b.move(to: p(200, 226)); b.addLine(to: p(200, 240)); b.addQuadCurve(to: p(182, 248), control: p(194, 252))
    b.move(to: p(200, 240)); b.addQuadCurve(to: p(218, 248), control: p(206, 252))
  }
  static func whiskers(_ side: Double) -> Path {
    func q(_ x: Double, _ y: Double) -> CGPoint { p(200 + (x - 200) * -side, y) }
    return Path { b in
      b.move(to: q(150, 232)); b.addLine(to: q(40, 224))
      b.move(to: q(150, 242)); b.addLine(to: q(48, 256))
      b.move(to: q(156, 252)); b.addLine(to: q(70, 288))
    }
  }

  /// A short flick now and then: 0 most of the time, a quick swing every `every` seconds.
  static func twitch(_ t: Double, every: Double, after: Double, size: Double) -> Double {
    guard t > 0 else { return 0 }
    let u = ((t + after).truncatingRemainder(dividingBy: every)) / 0.5
    guard u < 1 else { return 0 }
    return sin(u * .pi * 3) * (1 - u) * size
  }

  /// Draws her. `k` is the scale she's drawn at, so fine lines stay visible when she's small.
  static func draw(into c: GraphicsContext, k: Double, joy: Bool, look: CGPoint, blink: Bool, t: Double, fur: Color, eye: Color) {
    let hair = max(2.2, 0.7 / k), line = max(3.4, 1.1 / k)
    for side in [-1.0, 1] {
      // Ears turn about their base.
      let a = twitch(t, every: side < 0 ? 7 : 9.5, after: side < 0 ? 2.5 : 6, size: 0.2) * side
      let pivot = p(side < 0 ? 140 : 260, 150)
      var e = c
      e.translateBy(x: pivot.x, y: pivot.y); e.rotate(by: .radians(a)); e.translateBy(x: -pivot.x, y: -pivot.y)
      e.fill(ear(side), with: .color(fur))
      if k > 0.25 { e.stroke(earFur(side), with: .color(eye.opacity(0.85)), style: StrokeStyle(lineWidth: hair, lineCap: .round)) }
    }
    c.fill(head, with: .color(fur))
    if k > 0.2 { c.stroke(fringe, with: .color(fur), style: StrokeStyle(lineWidth: hair, lineCap: .round)) }
    for x in [150.0, 250] {
      if joy {
        c.stroke(Path { b in b.move(to: p(x - 24, 184)); b.addQuadCurve(to: p(x + 24, 184), control: p(x, 150)) }, with: .color(eye), style: StrokeStyle(lineWidth: max(8, 2 / k), lineCap: .round))
      } else if blink {
        c.stroke(Path { b in b.move(to: p(x - 26, 178)); b.addQuadCurve(to: p(x + 26, 178), control: p(x, 192)) }, with: .color(eye), style: StrokeStyle(lineWidth: max(6, 1.6 / k), lineCap: .round))
      } else {
        c.fill(Path(ellipseIn: CGRect(x: x - 35, y: 141, width: 70, height: 70)), with: .color(eye))
        let dx = look.x * 9, dy = look.y * 7
        c.fill(Path(ellipseIn: CGRect(x: x - 24 + dx, y: 154 + dy, width: 48, height: 48)), with: .color(fur))
        c.fill(Path(ellipseIn: CGRect(x: x + 3 + dx, y: 161 + dy, width: 14, height: 14)), with: .color(eye))
        if k > 0.2 { c.fill(Path(ellipseIn: CGRect(x: x - 11.6 + dx, y: 186.4 + dy, width: 5.2, height: 5.2)), with: .color(eye)) }
      }
    }
    c.fill(nose, with: .color(eye))
    c.stroke(mouth, with: .color(fur), style: StrokeStyle(lineWidth: line, lineCap: .round, lineJoin: .round))
    for side in [-1.0, 1] {
      let a = twitch(t, every: 5, after: 1 + (side < 0 ? 0 : 0.08), size: 0.07) * side
      let pivot = p(side < 0 ? 150 : 250, 240)
      var w = c
      w.translateBy(x: pivot.x, y: pivot.y); w.rotate(by: .radians(a)); w.translateBy(x: -pivot.x, y: -pivot.y)
      w.stroke(whiskers(side), with: .color(fur), style: StrokeStyle(lineWidth: max(3, 0.9 / k), lineCap: .round))
    }
  }
}

/// The cat at the top of the sidebar. She looks around, blinks and twitches, and watches your pointer.
struct CatLogo: View {
  @Environment(\.moving) private var moving
  var body: some View {
    TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !moving)) { tl in
      let play = Play.shared, t = tl.date.timeIntervalSinceReferenceDate
      // Eyes toward the pointer when it moved lately, otherwise a slow look around.
      let here = CGPoint(x: 40, y: 50), m = play.pointer
      let a = atan2(m.y - here.y, m.x - here.x), d = min(1, hypot(m.x - here.x, m.y - here.y) / 120)
      let glances: [CGPoint] = [.zero, CGPoint(x: -1, y: 0.1), CGPoint(x: -1, y: 0.1), .zero, CGPoint(x: 1, y: -0.2), CGPoint(x: 1, y: 0.2), CGPoint(x: 0, y: 0.5), .zero]
      let idle = t - play.pointerAt > 3
      let look = idle ? glances[Int(t / 0.9) % glances.count] : CGPoint(x: cos(a) * d, y: sin(a) * d)
      Cat(look: look, blink: !play.still && t.truncatingRemainder(dividingBy: 4.8) < 0.14, t: play.still ? 0 : t)
    }
  }
}

/// Lets the empty parts of the sidebar move the window.
struct WindowDrag: View { var body: some View { Color.clear.contentShape(.rect).gesture(WindowDragGesture()) } }

// MARK: - Footer

/// The ink bar at the bottom: the same action typed as a command, Dry run and Sound.
struct Footer: View {
  @Environment(Model.self) private var model
  @AppStorage("sound") private var sound = true
  @AppStorage("look") private var look = Look.bubbles.rawValue
  @State private var typed = ""
  var body: some View {
    @Bindable var model = model
    let want = command
    HStack(spacing: 18) {
      HStack(spacing: 8) {
        Text("~ %").font(.mono(13.5)).foregroundStyle(Ink.go.color)
        Text(typed).font(.mono(13.5)).lineLimit(1).truncationMode(.tail).textSelection(.enabled)
        TimelineView(.periodic(from: .now, by: 0.55)) { t in Ink.go.color.frame(width: 8, height: 16).opacity(Int(t.date.timeIntervalSinceReferenceDate / 0.55) % 2 == 0 ? 1 : 0) }
      }
      .contextMenu { Button("Copy Command") { model.copy(want) } }
      Spacer(minLength: 8)
      if model.live { Text.label("Live", 10).foregroundStyle(Ink.grass.color).help("Changes you make in Finder or Terminal show up here by themselves.") }
      // Switches Caches, Projects, Files, Disk map and Apps between Bubbles and Blocks.
      Button {
        let next: Look = Play.shared.look == .bubbles ? .blocks : .bubbles
        look = next.rawValue; Play.shared.look = next; Sound.blip(next == .bubbles ? 620 : 440, 0.04)
      } label: {
        HStack(spacing: 7) { Image(systemName: (Look(rawValue: look) ?? .bubbles) == .bubbles ? "circle.grid.2x2.fill" : "square.grid.2x2.fill").font(.system(size: 11, weight: .bold)); Text.label(Look(rawValue: look)?.name ?? "Bubbles", 11) }
          .foregroundStyle(Ink.desk.color).contentShape(.rect)
      }
      .buttonStyle(Plain()).help("Draw the pages that free space as bubbles or as blocks.").accessibilityLabel("Look").accessibilityValue(Look(rawValue: look)?.name ?? "Bubbles")
      toggle("Dry run", $model.dry)
      toggle("Sound", Binding(get: { sound }, set: { sound = $0; Sound.on = $0 }))
    }
    .padding(.horizontal, 18).frame(width: 984, height: 44).background(Ink.ink.color).foregroundStyle(Ink.paper.color)
    .task(id: want) {
      while typed != want {
        var k = 0
        let a = Array(typed), b = Array(want)
        while k < a.count && k < b.count && a[k] == b[k] { k += 1 }
        typed = a.count > k ? String(a.prefix(max(k, a.count - 5))) : String(b.prefix(a.count + 2))
        try? await Task.sleep(for: .milliseconds(22))
        if Task.isCancelled { return }
      }
    }
  }
  private func toggle(_ name: String, _ on: Binding<Bool>) -> some View {
    Button { on.wrappedValue.toggle(); Sound.blip(on.wrappedValue ? 660 : 330, 0.04) } label: {
      HStack(spacing: 7) { (on.wrappedValue ? Ink.go : Ink.ink).color.frame(width: 13, height: 13).overlay { Rectangle().strokeBorder((on.wrappedValue ? Ink.go : Ink.desk).color, lineWidth: 2) }; Text.label(name, 11) }
        .foregroundStyle(Ink.desk.color).contentShape(.rect)
    }
    .buttonStyle(Plain()).accessibilityAddTraits(.isToggle).accessibilityValue(on.wrappedValue ? "On" : "Off")
  }
  private var command: String {
    let p = model.page, picked = model.ready, run = model.dry ? "" : " --run"
    func quote(_ s: String) -> String { s.rangeOfCharacter(from: .init(charactersIn: " ()'&")) == nil ? s : "\"\(s)\"" }
    if model.sheet == .cleaning { return "endod clean --chosen" + run }
    switch p {
    case .overview where model.phase != .done: return "endod scan"
    case .overview: return picked.isEmpty ? "endod gc" : "endod clean --chosen" + run
    case .caches: return picked.isEmpty ? "endod gc" : "endod gc " + picked.map { quote($0.id) }.joined(separator: " ") + run
    case .projects, .files, .apps: return picked.isEmpty ? "endod \(p.command)" : "endod \(p.command) rm " + picked.map { quote(($0.project ?? $0.paths[0]).tilde) }.joined(separator: " ") + run
    case .map: return "endod map " + quote(model.mapPath.tilde)
    case .startup: return model.startupTab == "left" ? "endod daemons prune" + run : "endod daemons"
    case .ai: return model.aiDraft.isEmpty ? "endod ai" : "endod ai off \(model.aiDraft.count == Intelligence.features.count ? "--all" : model.aiDraft.sorted().joined(separator: " "))" + run
    default: return "endod \(p.command)"
    }
  }
}

// MARK: - The page card and effects

struct PageCard: View {
  @Environment(\.moving) private var moving
  var body: some View {
    TimelineView(.animation(minimumInterval: 1.0 / 60, paused: !moving)) { tl in
      let play = Play.shared
      let _ = play.advance(tl.date.timeIntervalSinceReferenceDate)
      let c = play.card, p = c.page, dark = p.dress.dark, n = (Page.allCases.firstIndex(of: p) ?? 0) + 1
      VStack(alignment: .leading, spacing: 0) {
        Hem(kind: p.hem.0, color: p.hem.1)
        VStack(alignment: .leading, spacing: 0) {
          Text.label("Page \(n) of 12", 11).foregroundStyle((dark ? RGB(0xcdb99a) : Ink.soft).color)
          Text(p.short.uppercased()).font(.disp(76)).lineLimit(1).minimumScaleFactor(0.5).padding(.top, 8).padding(.bottom, 6)
          Text(p.quip).font(.system(size: 15)).foregroundStyle((dark ? RGB(0xcdb99a) : Ink.soft).color).fixedSize(horizontal: false, vertical: true)
        }.padding(EdgeInsets(top: 16, leading: 22, bottom: 20, trailing: 22))
        Spacer(minLength: 0)
      }
      .foregroundStyle((dark ? Ink.paper : Ink.ink).color)
      .frame(width: c.hw * 2, height: c.hh * 2, alignment: .topLeading)
      .background((dark ? Ink.ink : p.dress == .sand ? Ink.paper2 : Ink.paper3).color)
      .overlay { Rectangle().strokeBorder((dark ? RGB(0x120b09) : Ink.ink).color, lineWidth: 3) }
      .background { Ink.ink.color.opacity(0.6).offset(x: 8, y: 8) }
      .contentShape(.rect)
      .rotationEffect(.radians(c.a)).scaleEffect(c.s)
      .position(x: c.x, y: c.y)
      .opacity(c.on ? 1 : 0)
    }
    .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("win"))
      .onChanged { v in
        let play = Play.shared
        play.mouse = v.location
        if play.card.held == nil { play.grab(v.startLocation) }
      }
      .onEnded { v in Play.shared.mouse = v.location; Play.shared.letGo(v.location) })
    .pointer(.hand).accessibilityHidden(true)
  }
}

struct Effects: View {
  @Environment(\.moving) private var moving
  var body: some View {
    TimelineView(.animation(minimumInterval: 1.0 / 60, paused: !moving)) { tl in
      Canvas { c, _ in
        let play = Play.shared
        play.advance(tl.date.timeIntervalSinceReferenceDate)
        if play.shake != nil { play.shake = nil; DispatchQueue.main.async { NotificationCenter.default.post(name: .shake, object: nil) } }
        c.withCGContext { g in play.drawEffects(g) }
        for p in play.pops {
          let u = (play.t - p.t0) / 1.2, e = 1 - pow(1 - min(1, u * 1.3), 3)
          let s = u < 0.15 ? 0.4 + u / 0.15 * 0.75 : 1.15 - min(0.15, (u - 0.15) * 0.5), y = p.y - (u < 0.15 ? u / 0.15 * 14 : 14 + (80 - 14) * e)
          var d = c; d.opacity = u < 0.6 ? 1 : max(0, 1 - (u - 0.6) / 0.4); d.translateBy(x: p.x, y: y); d.scaleBy(x: s, y: s)
          outlined(&d, Text(p.text.uppercased()).font(.disp(32)), Ink.go, at: .zero)
          if !p.sub.isEmpty { d.draw(Text(p.sub.uppercased()).font(.mono(15)).foregroundColor(Ink.ink.color), at: CGPoint(x: 0, y: 26)) }
        }
        if let st = play.stamp {
          let u = (play.t - st.t0) / 1.5
          let (s, r, o): (Double, Double, Double) = u < 0.55 ? (mix(2.4, 0.92, u / 0.55), mix(-14, -5, u / 0.55), u / 0.55) : u < 0.8 ? (mix(0.92, 1, (u - 0.55) / 0.25), -6, 1) : (1, -6, max(0, 1 - (u - 0.8) / 0.2))
          var d = c; d.opacity = o; d.translateBy(x: 496, y: 334); d.rotate(by: .degrees(r)); d.scaleBy(x: s, y: s)
          let t = Text(st.text.uppercased()).font(.disp(118))
          d.draw(t.foregroundColor(Ink.ink.color), at: CGPoint(x: 7, y: 7))
          outlined(&d, t, Ink.go, at: .zero, width: 3)
        }
      }
    }
    .frame(width: 1200, height: 760).accessibilityHidden(true)
  }
  private func outlined(_ c: inout GraphicsContext, _ t: Text, _ color: RGB, at p: CGPoint, width: Double = 1.5) {
    let ink = c.resolve(t.foregroundColor(Ink.ink.color)), fill = c.resolve(t.foregroundColor(color.color))
    for (x, y) in [(-1.0, 0.0), (1, 0), (0, -1), (0, 1), (-0.7, -0.7), (0.7, 0.7), (-0.7, 0.7), (0.7, -0.7)] { c.draw(ink, at: CGPoint(x: p.x + x * width, y: p.y + y * width)) }
    c.draw(fill, at: p)
  }
}

struct ToastView: View {
  @Environment(Model.self) private var model
  let toast: Model.Toast
  var body: some View {
    HStack(spacing: 14) {
      Text(toast.text).fixedSize(horizontal: false, vertical: true)
      if let b = toast.button { Button(b) { toast.action?() }.buttonStyle(Plain()).fontWeight(.bold).foregroundStyle(Ink.go.color) }
    }
    .font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.paper.color).padding(.horizontal, 18).padding(.vertical, 11).frame(maxWidth: 520)
    .background(Ink.ink.color).background { Ink.ink.color.opacity(0.33).offset(x: 4, y: 4) }
    .position(x: 708, y: 760 - 62 - 22).transition(.move(edge: .bottom).combined(with: .opacity))
  }
}

// MARK: - Dialogs

/// A woven-topped dialog that drops in.
struct Sheet<Content: View>: View {
  var hem = (0, Ink.marigold)
  var width = 470.0
  let close: () -> Void
  @ViewBuilder let content: Content
  @State private var shown = false
  var body: some View {
    ZStack {
      Ink.ink.color.opacity(0.66).onTapGesture(perform: close)
      VStack(alignment: .leading, spacing: 0) {
        Hem(kind: hem.0, color: hem.1)
        VStack(alignment: .leading, spacing: 10) { content }.padding(EdgeInsets(top: 20, leading: 26, bottom: 24, trailing: 26))
      }
      .frame(width: width).background(Ink.paper3.color).overlay { Rectangle().strokeBorder(Ink.ink.color, lineWidth: 3) }
      .background { Ink.ink.color.offset(x: 9, y: 9) }
      .rotationEffect(.degrees(shown ? 0 : -2)).offset(y: shown ? 0 : -50).opacity(shown ? 1 : 0)
      .onAppear { withAnimation(.spring(response: 0.42, dampingFraction: 0.62)) { shown = true } }
    }
    .frame(width: 1200, height: 760)
  }
}

struct Dialog: View {
  @Environment(Model.self) private var model
  let sheet: Model.Sheet
  var body: some View {
    switch sheet {
    case .review(let items): Sheet(hem: (0, Ink.marigold), close: close) { review(items) }
    case .receipt(let r): Sheet(hem: (1, Ink.forest), close: close) { receipt(r) }
    case .cleaning: EmptyView()
    }
  }
  private func close() { withAnimation(.smoothly) { model.sheet = nil } }
  private func title(_ t: String, _ s: String) -> some View {
    VStack(alignment: .leading, spacing: 8) { Text(t.uppercased()).font(.disp(44)).fixedSize(horizontal: false, vertical: true); Text(s).foregroundStyle(Ink.soft.color).fixedSize(horizontal: false, vertical: true) }.padding(.bottom, 4)
  }
  private func rows<D: RandomAccessCollection, V: View>(_ data: D, @ViewBuilder _ row: @escaping (D.Element) -> V) -> some View where D.Element: Identifiable {
    ScrollView { LazyVStack(spacing: 0) { ForEach(data) { d in row(d).frame(minHeight: 38); Dashes() } } }.frame(height: min(220, CGFloat(data.count) * 46 + 2)).padding(.bottom, 8)
  }

  @ViewBuilder private func review(_ items: [Item]) -> some View {
    let uninstall = items.contains(where: \.removesApp), open = items.filter { $0.removesApp && $0.tag == "Open now" }
    let total = size(model.bytes(items)), trash = items.filter { $0.method == .trash }, gone = items.count - trash.count
    title(uninstall ? (items.count == 1 ? "Uninstall \(items[0].name)?" : "Uninstall \(plural(items.filter(\.removesApp).count, "app"))?") : model.dry ? "Preview \(total)" : trash.isEmpty ? "Delete \(total)?" : gone == 0 ? "Trash \(total)?" : "Clean \(total)?",
      uninstall ? "\(total) in \(plural(items.reduce(0) { $0 + $1.paths.count }, "item")). Move to Trash keeps them until you empty it, and History can put them back. Delete permanently frees the space now and can't be undone. Endod asks for Touch ID or your password first.\(open.isEmpty ? "" : " \(open.map(\.name).joined(separator: ", ")) will be asked to quit, so save your work.")"
      : model.dry ? "Dry run is on. The preview checks every item and changes nothing. You can also do it for real, just this once."
      : trash.isEmpty ? (items.contains { $0.caution } ? "Read the notes in tomato first. Deleted files can't be put back." : "These are deleted right away. Apps and tools rebuild them when needed.")
      : gone == 0 ? "The space comes back when you empty the Trash. Until then, you can put everything back from History." : "\(plural(trash.count, "item")) go to the Trash. The rest is deleted right away.")
    rows(items) { i in
      HStack(spacing: 8) {
        VStack(alignment: .leading, spacing: 1) { Text(i.name).font(.system(size: 14, weight: .semibold)).lineLimit(1); Text(i.pieces.isEmpty ? i.command.first ?? "" : i.removesApp ? "App and \(plural(i.paths.count - 1, "related file"))" : plural(i.paths.count, "file")).font(.system(size: 11.5)).foregroundStyle(Ink.soft.color).lineLimit(1).truncationMode(.middle).help(i.command.joined(separator: "\n")) }
        Spacer()
        if i.caution { Text(i.tag).font(.system(size: 12)).foregroundStyle(Ink.go2.color) }
        Text(i.tag == "Size unknown" ? "?" : size(i.bytes)).font(.mono(12.5))
      }.padding(.vertical, 5)
    }
    if uninstall {
      // Where the app goes is the person's choice. Both ask for Touch ID or the password first.
      VStack(spacing: 10) {
        HStack(spacing: 10) {
          Button("Move to Trash") { model.clean(items, real: true) }.buttonStyle(Chunky(alt: model.dry, small: true)).frame(maxWidth: .infinity)
            .keyboardShortcut(model.dry ? nil : .defaultAction)
            .help("The app and its files go to the Trash. History can put them back.")
          Button("Delete permanently") { model.clean(items, real: true, forever: true) }.buttonStyle(Chunky(alt: true, small: true)).frame(maxWidth: .infinity)
            .help("The app and its files are deleted now. This can't be undone.")
        }
        HStack(spacing: 10) {
          if model.dry { Button("Run preview") { model.clean(items) }.buttonStyle(Chunky(small: true)).keyboardShortcut(.defaultAction) }
          Button("Keep all") { close() }.buttonStyle(Chunky(alt: true, small: true))
          Spacer(minLength: 0)
        }
      }
    } else {
      HStack(spacing: 10) {
        if model.dry {
          Button("Run preview") { model.clean(items) }.buttonStyle(Chunky(small: true)).keyboardShortcut(.defaultAction)
          Button("For real") { model.clean(items, real: true) }.buttonStyle(Chunky(alt: true, small: true))
        } else {
          Button(trash.isEmpty ? "Delete" : gone == 0 ? "Trash" : "Clean") { model.clean(items, real: true) }.buttonStyle(Chunky(small: true)).keyboardShortcut(.defaultAction)
        }
        Button("Keep all") { close() }.buttonStyle(Chunky(alt: true, small: true))
      }
    }
  }

  @ViewBuilder private func receipt(_ r: Receipt) -> some View {
    let skipped = r.lines.filter { !$0.outcome.good }
    title(r.title, r.dry ? "This was a preview, so nothing changed. Turn off Dry run at the bottom of the window when you want to do it."
      : [r.trashed > 0 ? "Empty the Trash to get that space back." : "", r.deleted > 0 ? "You have \(size(model.free)) free now. macOS can take a moment to catch up." : "", skipped.isEmpty ? "" : "\(plural(skipped.count, "item")) stayed. The reasons are below."].filter { !$0.isEmpty }.joined(separator: " "))
    rows(r.lines) { l in
      HStack(spacing: 8) {
        VStack(alignment: .leading, spacing: 1) { Text(l.name).font(.system(size: 14, weight: .semibold)).lineLimit(1); Text(l.outcome.text).font(.system(size: 11.5)).foregroundStyle((l.outcome.good ? Ink.soft : Ink.go2).color).fixedSize(horizontal: false, vertical: true) }
        Spacer(); Text(size(l.bytes)).font(.mono(12.5))
      }.padding(.vertical, 5)
    }
    HStack(spacing: 10) {
      Button("Done") { close() }.buttonStyle(Chunky(small: true)).keyboardShortcut(.defaultAction)
      if r.dry { Button("Dry run off") { model.dry = false; close() }.buttonStyle(Chunky(alt: true, small: true)) }
      else { Button("History") { close(); model.go(.history) }.buttonStyle(Chunky(alt: true, small: true)) }
    }
  }
}

struct Search: View {
  @Environment(Model.self) private var model
  @State private var word = ""
  @State private var index = 0
  @FocusState private var focus: Bool
  struct Hit: Identifiable { let id: String; let name: String; let note: String; let go: () -> Void }

  var body: some View {
    let hits = self.hits
    Sheet(hem: (0, Ink.marigold), width: 520, close: { model.searching = false }) {
      TextField("Search pages, projects, apps", text: $word).textFieldStyle(.plain).font(.system(size: 22, weight: .bold)).focused($focus).padding(.bottom, 10)
        .overlay(alignment: .bottom) { Ink.ink.color.frame(height: 3) }
        .onSubmit { if hits.indices.contains(index) { pick(hits[index]) } }.onChange(of: word) { index = 0 }
        .onKeyPress(.downArrow) { index = min(hits.count - 1, index + 1); return .handled }.onKeyPress(.upArrow) { index = max(0, index - 1); return .handled }
      VStack(spacing: 0) {
        ForEach(Array(hits.enumerated()), id: \.element.id) { i, h in
          Button { pick(h) } label: {
            HStack(spacing: 8) { Text(h.name).font(.system(size: 14, weight: .semibold)).lineLimit(1).truncationMode(.middle); Spacer(); Text(h.note).font(.system(size: 12.5)).foregroundStyle(Ink.soft.color).lineLimit(1) }
              .padding(.horizontal, 6).frame(height: 38).background(i == index ? Ink.paper.color : .clear).contentShape(.rect)
          }.buttonStyle(Plain()).onHover { if $0 { index = i } }
          Dashes()
        }
        if hits.isEmpty { Lead(text: "Nothing has that name. Try part of a folder or app.").padding(.top, 16) }
        Spacer(minLength: 0)
      }.frame(height: 300, alignment: .top).padding(.top, 8)
    }
    .onAppear { focus = true }
  }
  private func pick(_ h: Hit) { model.searching = false; h.go() }
  private var hits: [Hit] {
    var all = Page.allCases.map { p in Hit(id: p.id, name: p.name, note: "endod " + p.command) { model.go(p) } }
    if !word.isEmpty {
      for i in model.findings?.items ?? [] where i.section != .map {
        let page: Page = switch i.section { case .caches: .caches; case .projects: .projects; case .files: .files; case .apps: .apps; default: .startup }
        all.append(Hit(id: i.id, name: i.name, note: size(i.bytes)) {
          if i.section == .caches { model.cacheGroup = i.group }; if i.section == .files { model.fileTab = i.group }; if i.section == .apps { model.appTab = i.group }; if page == .startup { model.startupTab = "left" }
          model.go(page); model.info = .item(i.id)
        })
      }
      all += Tweaks.all.map { t in Hit(id: "t" + t.id, name: t.name, note: t.group) { model.tweakGroup = t.group; model.go(.tweaks); model.info = .tweak(t.id) } }
      all += Intelligence.features.map { f in Hit(id: "a" + f.id, name: f.name, note: "Apple Intelligence") { model.go(.ai); model.info = .ai(f.id) } }
      all = all.filter { $0.name.localizedCaseInsensitiveContains(word) || $0.note.localizedCaseInsensitiveContains(word) }
    }
    return Array(all.prefix(7))
  }
}

struct MenuBar: View {
  @Environment(Model.self) private var model
  @Environment(\.openWindow) private var openWindow
  var body: some View {
    let ready = model.bytes(model.everywhere)
    VStack(alignment: .leading, spacing: 10) {
      Text("\(size(model.free)) free").font(.system(size: 16, weight: .semibold))
      Text(model.phase == .done ? "\(size(ready)) chosen to clean." : "Scan to see what can go.").foregroundStyle(.secondary)
      HStack { Button("Open Endod") { openWindow(id: "main"); NSApp.activate() }; Spacer(); Button("Quit") { NSApp.terminate(nil) } }
    }.padding(16).frame(width: 250).onAppear { model.free = Disk.free() }
  }
}
