import EndodCore
import SwiftUI

@main struct EndodApp: App {
  @State private var model = Model()
  @AppStorage("menuBar") private var menuBar = false
  @AppStorage("macPointer") private var macPointer = false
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
    }
    .font(.system(size: 14)).foregroundStyle(Ink.ink.color).pointer(.arrow)
    .coordinateSpace(.named("win"))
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
      if new == .scanning { for c in Play.shared.cloths.values { c.knit = 0; c.ghost = 0 }; Sound.blip(200, 0.4, 800, 0.02, square: false) }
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

  /// A new page: the hero hops there, the picture arrives its own way, and the page card crashes in.
  private func arrive(_ old: Page, _ new: Page) {
    let play = Play.shared
    play.pageAt = play.t; play.page = new; play.mapZoom = nil
    show.hot = nil; show.tip = nil
    for b in play.bits.values { b.grow = 0 }
    play.hopTo(new)
    guard !still else { return }
    play.showCard(new)
    show.cardOn = true
    Task {
      while Play.shared.card.on { try? await Task.sleep(for: .milliseconds(150)) }
      show.cardOn = false
    }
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
          Berry(joy: false, look: .zero, blink: false).frame(width: 38, height: 42)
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
    .overlay(alignment: .topLeading) { Hero() }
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
        Image(systemName: page.symbol).font(.system(size: 13, weight: .bold)).frame(width: 18).opacity(on ? 0 : 1)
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
    }
    .padding(EdgeInsets(top: 12, leading: 16, bottom: 14, trailing: 16)).overlay(alignment: .top) { Ink.ink.color.frame(height: 3) }
  }
}

/// The soapberry. It hops down the sidebar to the page you open, and watches your pointer.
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
      let hx = 5 + 17.0, hy = y + jump + 20, a = atan2(play.mouse.y - hy, play.mouse.x - hx), d = min(1.5, hypot(play.mouse.x - hx, play.mouse.y - hy) / 60)
      Berry(joy: joy, look: CGPoint(x: cos(a) * d, y: sin(a) * d), blink: play.t.truncatingRemainder(dividingBy: 3.4) < 0.12)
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

/// The soapberry, drawn from shapes.
struct Berry: View {
  let joy: Bool
  let look: CGPoint
  let blink: Bool
  var body: some View {
    Canvas { c, s in
      c.scaleBy(x: s.width / 34, y: s.height / 38); c.translateBy(x: 17, y: 21)
      let ink = Ink.ink.color
      func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
      c.stroke(Path { $0.move(to: p(0, -12.5)); $0.addLine(to: p(1.5, -18)) }, with: .color(ink), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
      let leaf = Path { $0.move(to: p(1.2, -16.5)); $0.addCurve(to: p(14, -19), control1: p(4, -22), control2: p(11, -22.5)); $0.addCurve(to: p(1.2, -16.5), control1: p(10.5, -15.4), control2: p(5, -14.6)); $0.closeSubpath() }
      c.fill(leaf, with: .color(Ink.forest.color)); c.stroke(leaf, with: .color(ink), style: StrokeStyle(lineWidth: 2, lineJoin: .round))
      for x in [-6.0, 6] { c.fill(Path(ellipseIn: CGRect(x: x - 4.2, y: 14.5 - 2.6, width: 8.4, height: 5.2)), with: .color(ink)) }
      let body = Path(ellipseIn: CGRect(x: -13.5, y: -13.5, width: 27, height: 27))
      c.fill(body, with: .color(Ink.berry.color)); c.stroke(body, with: .color(ink), lineWidth: 2.5)
      c.stroke(Path { $0.move(to: p(-8.5, -6.5)); $0.addQuadCurve(to: p(-0.5, -11.5), control: p(-6.5, -10.8)) }, with: .color(RGB(0xfff3cf).color), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
      for x in [-8.6, 8.6] { c.fill(Path(ellipseIn: CGRect(x: x - 2.5, y: 5.6 - 1.5, width: 5, height: 3)), with: .color(RGB(0xf0886a).color)) }
      if joy {
        c.stroke(Path { $0.move(to: p(-8, 0.5)); $0.addQuadCurve(to: p(-1.6, 0.5), control: p(-4.8, -3.9)); $0.move(to: p(1.6, 0.5)); $0.addQuadCurve(to: p(8, 0.5), control: p(4.8, -3.9)) }, with: .color(ink), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
        c.fill(Path { $0.move(to: p(-4.2, 4.6)); $0.addQuadCurve(to: p(4.2, 4.6), control: p(0, 12.2)); $0.closeSubpath() }, with: .color(ink))
      } else {
        for x in [-4.6, 4.6] {
          let eye = Path(ellipseIn: blink ? CGRect(x: x - 3.5, y: -0.9, width: 7, height: 1) : CGRect(x: x - 3.5, y: -4.8, width: 7, height: 8.6))
          c.fill(eye, with: .color(Ink.paper3.color)); c.stroke(eye, with: .color(ink), lineWidth: 1.6)
          if !blink { c.fill(Path(ellipseIn: CGRect(x: x + look.x - 2, y: look.y - 2, width: 4, height: 4)), with: .color(ink)) }
        }
        c.stroke(Path { $0.move(to: p(-3, 6.2)); $0.addQuadCurve(to: p(3, 6.2), control: p(0, 8.8)) }, with: .color(ink), style: StrokeStyle(lineWidth: 2, lineCap: .round))
      }
    }
    .accessibilityHidden(true)
  }
}

/// Lets the empty parts of the sidebar move the window.
struct WindowDrag: View { var body: some View { Color.clear.contentShape(.rect).gesture(WindowDragGesture()) } }

// MARK: - Footer

/// The ink bar at the bottom: the same action typed as a command, Dry run and Sound.
struct Footer: View {
  @Environment(Model.self) private var model
  @AppStorage("sound") private var sound = true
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
      uninstall ? "\(total) and \(plural(items.reduce(0) { $0 + $1.paths.count }, "item")) go to the Trash. You can put them back from History. macOS asks for your password first.\(open.isEmpty ? "" : " \(open.map(\.name).joined(separator: ", ")) will be asked to quit, so save your work.")"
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
    HStack(spacing: 10) {
      if model.dry {
        Button("Run preview") { model.clean(items) }.buttonStyle(Chunky(small: true)).keyboardShortcut(.defaultAction)
        Button(uninstall ? "Uninstall" : "For real") { model.clean(items, real: true) }.buttonStyle(Chunky(alt: true, small: true))
      } else {
        Button(uninstall ? "Uninstall" : trash.isEmpty ? "Delete" : gone == 0 ? "Trash" : "Clean") { model.clean(items, real: true) }.buttonStyle(Chunky(small: true)).keyboardShortcut(.defaultAction)
      }
      Button("Keep all") { close() }.buttonStyle(Chunky(alt: true, small: true))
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
