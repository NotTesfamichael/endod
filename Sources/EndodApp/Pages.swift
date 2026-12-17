import EndodCore
import SwiftUI

struct PageView: View {
  @Environment(Model.self) private var model
  let space: Namespace.ID
  var body: some View {
    switch model.page {
    case .overview: Overview(space: space)
    case .map: MapPage()
    default:
      ScrollView {
        VStack(alignment: .leading, spacing: 14) { content }.padding(EdgeInsets(top: 2, leading: 10, bottom: 18, trailing: 18))
      }.id(model.page)
    }
  }

  @ViewBuilder private var content: some View {
    switch model.page {
    case .caches: CachesPage(space: space)
    case .projects: ProjectsPage(space: space)
    case .files: FilesPage(space: space)
    case .apps: AppsPage(space: space)
    case .ai: AIPage(space: space)
    case .startup: StartupPage(space: space)
    case .guardian: GuardPage(space: space)
    case .tweaks: TweaksPage(space: space)
    case .autopilot: AutopilotPage(space: space)
    case .history: HistoryPage(space: space)
    default: EmptyView()
    }
  }
}

/// Shown until the disk has been read.
struct NeedsScan: View {
  @Environment(Model.self) private var model
  var body: some View {
    if model.phase == .scanning { Empty(title: "Reading your disk", text: "This page fills in as soon as it's ready.", busy: true) {} }
    else { Empty(title: "Scan first", text: "Endod needs to look at your disk once. It only reads.") { Button("Scan this Mac") { model.scan() }.buttonStyle(Pill(main: true)) } }
  }
}

// MARK: - Overview

struct Overview: View {
  @Environment(Model.self) private var model
  let space: Namespace.ID
  var body: some View {
    ScrollView {
      VStack(spacing: 12) {
        Hero()
        HStack(spacing: 12) { tiles }
      }.padding(EdgeInsets(top: 2, leading: 10, bottom: 18, trailing: 18))
    }.scrollBounceBehavior(.basedOnSize)
  }

  @ViewBuilder private var tiles: some View {
    let caches = model.items(.caches).filter(\.selectable), projects = model.items(.projects).filter(\.selectable)
    let unused = model.items(.apps).filter { $0.selectable && $0.months >= 9 }, old = projects.filter { $0.months >= 6 }
    let done = model.phase == .done, ready = model.bytes(caches.filter { model.selected.contains($0.id) })
    if done {
      tile(.caches, size(model.bytes(caches)), "In \(plural(caches.count, "place")). \(ready == 0 ? "Nothing" : size(ready)) is selected.")
      tile(.projects, size(model.bytes(projects)), "\(old.count) of \(projects.count) projects are 6+ months old.") { model.minimumAge = old.isEmpty ? 0 : 6 }
      if model.findings?.pending.contains(.apps) == true { tile(.apps, "…", "Measuring your apps.") }
      else { tile(.apps, "\(unused.count) unused", unused.isEmpty ? "You use everything here." : "Not opened for 9+ months. \(size(model.bytes(unused))).") }
    } else {
      tile(.caches, "?", "Scan to measure.")
      tile(.projects, "?", "Scan to measure.")
      tile(.apps, "?", "Scan to find unused ones.")
    }
    tile(.startup, "\(model.groups.filter(\.enabled).count) start", "They run in the background.")
    let bad = model.checks.filter { $0.good == false }
    if bad.isEmpty { tile(.ai, "\(Intelligence.features.count - model.aiOff.count) on", "AI features. Keep them or turn them off.") }
    else { tile(.guardian, "\(model.checks.count - bad.count) of \(model.checks.count)", bad.count == 1 ? "\(bad[0].name): \(bad[0].detail.prefix(1).lowercased() + bad[0].detail.dropFirst())." : "\(bad.count) checks need a look.") }
  }

  private func tile(_ page: Page, _ value: String, _ text: String, before: @escaping () -> Void = {}) -> some View {
    Tile(page: page, value: value, text: text, space: space) { before(); model.go(page) }
  }
}

struct Tile: View {
  @Environment(Model.self) private var model
  let page: Page
  let value: String
  let text: String
  let space: Namespace.ID
  let open: () -> Void
  @State private var over = false
  var body: some View {
    let parts = value.split(separator: " ", maxSplits: 1).map(String.init)
    Button(action: open) {
      VStack(alignment: .leading, spacing: 0) {
        HStack(spacing: 8) {
          Image(systemName: page.symbol).font(.system(size: 13, weight: .semibold))
          Text(page.name).font(.system(size: 13, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
          Spacer(minLength: 0)
          Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold)).opacity(0.7).offset(x: over ? 4 : 0)
        }
        HStack(alignment: .firstTextBaseline, spacing: 4) {
          Text(parts[0]).font(.system(size: 36, weight: .semibold)).tracking(-1).contentTransition(.numericText())
          if parts.count > 1 { Text(parts[1]).font(.system(size: 14, weight: .semibold)) }
        }.lineLimit(1).padding(.top, 8)
        Text(text).font(.system(size: 12)).opacity(0.93).multilineTextAlignment(.leading).lineLimit(3)
        Spacer(minLength: 0)
      }
      .padding(16).frame(maxWidth: .infinity, minHeight: 218, maxHeight: 218, alignment: .topLeading)
      .background(alignment: .bottom) { LiveScene(page: page, facts: model.facts(page), rate: over ? 30 : 15).frame(height: 108).scaleEffect(over ? 1.06 : 1, anchor: .bottom) }
      .foregroundStyle(.white)
      .background { Glow(hue: page.hue).matchedGeometryEffect(id: page, in: space) }
      .clipShape(.rect(cornerRadius: 24, style: .continuous))
      .shadow(color: oklch(0.45, 0.18, page.hue, over ? 0.5 : 0.35), radius: over ? 18 : 12, y: over ? 14 : 8)
      .offset(y: over ? -5 : 0)
    }
    .buttonStyle(Plain()).onHover { over = $0 }.animation(.bouncy, value: over)
  }
}

struct Hero: View {
  @Environment(Model.self) private var model
  @Environment(\.theme) private var theme
  @Environment(\.moving) private var moving
  @State private var width: CGFloat = 900
  @State private var lastX: CGFloat = 0

  var body: some View {
    let picked = model.items(.caches).filter { model.selected.contains($0.id) && $0.selectable }, ready = model.bytes(picked)
    ZStack(alignment: .topLeading) {
      PoolView(sea: model.sea, moving: moving)
      words(ready).padding(EdgeInsets(top: 28, leading: 32, bottom: 0, trailing: 0))
      if model.phase == .done && width > 700 { Floats(sea: model.sea, width: width) }
      HStack(spacing: 10) {
        switch model.phase {
        case .idle: Button { model.scan() } label: { Label("Scan this Mac", systemImage: "magnifyingglass") }.buttonStyle(Dark())
        case .scanning: Button("Stop") { model.stopScan() }.buttonStyle(Pill(big: true))
        case .done:
          if ready > 0 {
            Button { model.review(picked) } label: { Label("Clean \(size(ready))", systemImage: "bubbles.and.sparkles") }.buttonStyle(Dark())
            Button("Choose what goes") { model.go(.caches) }.buttonStyle(Pill(big: true))
          } else {
            Button("See optional clean-ups") { model.go(.caches) }.buttonStyle(Dark())
            Button("Scan again") { model.scan() }.buttonStyle(Pill(big: true))
          }
        }
      }.padding(28).frame(maxHeight: .infinity, alignment: .bottom)
    }
    .frame(height: 366).clipShape(.rect(cornerRadius: 28, style: .continuous)).card(28)
    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    .onContinuousHover { hover in
      guard case .active(let at) = hover else { return }
      let speed = at.x - lastX
      if abs(at.y - 366 * CGFloat(1 - model.sea.level)) < 70 { model.sea.push(at.x / width, min(4, max(-4, speed * 0.12))) }
      lastX = at.x
    }
    .onChange(of: target(ready), initial: true) { _, new in model.sea.target = new }
    .onChange(of: model.phase, initial: true) { _, new in model.sea.raining = new == .scanning }
  }

  private func target(_ ready: Int64) -> Float {
    switch model.phase {
    case .idle: 0.16
    case .scanning: 0.16 + 0.2 * Float(1 - exp(-Double(model.progress.items) / 1_200_000))
    case .done: ready > 0 ? 0.2 + 0.15 * min(1, Float(ready) / 40e9) : 0.05
    }
  }

  @ViewBuilder private func words(_ ready: Int64) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      switch model.phase {
      case .idle:
        Text("What can we wash off this Mac?").font(.system(size: 22, weight: .semibold))
        Text("Scan to find out. It takes a few seconds, only reads, and never deletes.").font(.system(size: 14)).foregroundStyle(theme.dim).frame(width: 340, alignment: .leading)
      case .scanning:
        status(model.progress.path.isEmpty ? "Starting" : "Reading " + model.progress.path.tilde)
        Text("Looked at so far").font(.system(size: 21, weight: .semibold))
        big(size(model.progress.bytes))
        Text("\(model.progress.items.formatted()) files and folders").foregroundStyle(theme.dim).monospacedDigit()
      case .done:
        status(model.findings?.pending.isEmpty == false ? "Still comparing files and measuring apps" : "Scan finished in \(String(format: "%.0f", model.findings?.scan.seconds ?? 0)) s")
        if ready > 0 {
          Text("Ready to wash away").font(.system(size: 21, weight: .semibold))
          big(size(ready))
          Text("Caches that rebuild when needed.").font(.system(size: 14)).foregroundStyle(theme.dim)
        } else {
          Text("All clean.").font(.system(size: 21, weight: .semibold))
          big(size(model.free), "free")
          Text("Optional clean-ups are still there if you need more room.").font(.system(size: 14)).foregroundStyle(theme.dim)
        }
      }
    }.allowsHitTesting(false)
  }
  private func status(_ text: String) -> some View {
    HStack(spacing: 8) { Circle().fill(Theme.amber).frame(width: 8, height: 8); Text(text).font(.system(size: 12)).foregroundStyle(theme.dim).lineLimit(1).truncationMode(.middle) }.frame(maxWidth: 420, alignment: .leading).padding(.bottom, 8)
  }
  private func big(_ text: String, _ after: String = "") -> some View {
    let p = text.split(separator: " ").map(String.init)
    return HStack(alignment: .firstTextBaseline, spacing: 8) {
      Text(p[0]).font(.system(size: 88, weight: .bold)).tracking(-4).contentTransition(.numericText())
      Text(([p.count > 1 ? p[1] : "GB"] + (after.isEmpty ? [] : [after])).joined(separator: " ")).font(.system(size: 28, weight: .semibold))
    }.monospacedDigit().frame(height: 92).padding(.leading, -3)
  }
}

/// The dark main button that sits on the gold.
struct Dark: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.font(.system(size: 15, weight: .semibold)).padding(.horizontal, 24).frame(height: 48)
      .foregroundStyle(.white).background(Color(.sRGB, red: 0.09, green: 0.075, blue: 0.03), in: .capsule)
      .shadow(color: .black.opacity(0.3), radius: 10, y: 6)
      .scaleEffect(configuration.isPressed ? 0.95 : 1).animation(.bouncy, value: configuration.isPressed).contentShape(.capsule).pointer(.hand)
  }
}

/// The largest folders, floating on the pool.
struct Floats: View {
  @Environment(Model.self) private var model
  @Environment(\.moving) private var moving
  let sea: Sea
  let width: CGFloat
  var body: some View {
    let dirs = Array((model.findings?.scan.root.children ?? []).sorted { $0.bytes > $1.bytes }.prefix(5))
    let space = width - 440, sum = dirs.reduce(0) { $0 + radius($1, dirs) * 2 }, fit = min(1.5, Double(space) / max(1, sum))
    let order = (dirs.count > 3 ? [3, 1, 4, 0, 2] : [1, 0, 2]).filter { $0 < dirs.count }
    TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !moving)) { _ in
      let placed = place(order.map { (dirs[$0], min(74, radius(dirs[$0], dirs) * fit)) })
      ZStack { ForEach(placed, id: \.dir.path) { p in
        Bubble(name: p.dir.name, bytes: p.dir.bytes, radius: p.r, gold: gold(p.dir), time: sea.time)
          .rotationEffect(.degrees(p.tilt)).position(x: p.x, y: p.y)
          .onTapGesture { model.mapPath = p.dir.path; model.go(.map) }
          .accessibilityLabel("\(p.dir.name), \(size(p.dir.bytes)). Open in disk map").accessibilityAddTraits(.isButton)
      } }
    }.transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .bottom)))
  }
  private func radius(_ d: Dir, _ all: [Dir]) -> Double { max(34, 66 * sqrt(Double(d.bytes) / Double(max(1, all.first?.bytes ?? 1)))) }
  private struct Placed { let dir: Dir; let r, x, y, tilt: Double }
  private func place(_ list: [(Dir, Double)]) -> [Placed] {
    var x = Double(width) - 24 - list.reduce(0) { $0 + $1.1 * 2 + 4 }
    return list.map { dir, r in
      defer { x += r * 2 + 4 }
      let u = (x + r) / Double(width), y = Double(sea.surface(u, 366)), slope = Double(sea.surface(u + 0.02, 366) - sea.surface(u - 0.02, 366))
      return Placed(dir: dir, r: r, x: x + r, y: y - r * 0.28, tilt: min(9, max(-9, slope * 0.7)))
    }
  }
  /// The share of this folder that is selected for cleaning.
  private func gold(_ dir: Dir) -> Double {
    let prefix = dir.path + "/"
    let inside = model.items(.caches).filter { model.selected.contains($0.id) && $0.selectable && $0.paths.first?.hasPrefix(prefix) == true || $0.paths.first == dir.path && model.selected.contains($0.id) }
    return min(1, Double(model.bytes(inside)) / Double(max(1, dir.bytes)))
  }
}

struct Bubble: View {
  @Environment(\.theme) private var theme
  let name: String
  let bytes: Int64
  let radius: Double
  var gold = 0.0
  var time = 0.0
  var body: some View {
    let dark = theme.dark
    Circle().fill(RadialGradient(colors: dark ? [oklch(0.5, 0.02, 265), oklch(0.36, 0.03, 265), oklch(0.27, 0.03, 265)] : [.white, oklch(0.97, 0.005, 265), oklch(0.91, 0.012, 265)], center: UnitPoint(x: 0.34, y: 0.24), startRadius: 0, endRadius: radius * 1.6))
      .overlay {
        if gold > 0.005 {
          Canvas { c, s in
            let y = s.height * (1 - max(0.1, gold))
            func wave(_ k: Double) -> Path { Path { p in
              p.move(to: CGPoint(x: 0, y: s.height))
              for a in stride(from: 0, through: s.width, by: 4) { p.addLine(to: CGPoint(x: a, y: y + sin(a * 0.06 + time * 1.6 + k) * 3)) }
              p.addLine(to: CGPoint(x: s.width, y: s.height))
            } }
            c.opacity = 0.45; c.fill(wave(2), with: .color(Theme.gold))
            c.opacity = 1; c.fill(wave(0), with: .linearGradient(Gradient(colors: [Theme.gold, Theme.amber]), startPoint: CGPoint(x: 0, y: y), endPoint: CGPoint(x: 0, y: s.height)))
          }.clipShape(.circle)
        }
      }
      .overlay { Circle().strokeBorder(.white.opacity(dark ? 0.25 : 1), lineWidth: 1.5) }
      .overlay {
        if radius > 31 {
          VStack(spacing: 1) {
            Text(name).font(.system(size: radius > 48 ? 13 : 11, weight: .semibold)).lineLimit(1).truncationMode(.middle)
            Text(size(bytes)).font(.system(size: radius > 48 ? 12 : 11)).opacity(0.85)
          }.padding(.horizontal, 7).foregroundStyle(gold > 0.5 ? .black : theme.ink)
        }
      }
      .frame(width: radius * 2, height: radius * 2).contentShape(.circle)
      .shadow(color: .black.opacity(dark ? 0.4 : 0.18), radius: 9, y: 8)
  }
}

// MARK: - Cleaning pages

struct CachesPage: View {
  @Environment(Model.self) private var model
  @Environment(\.theme) private var theme
  let space: Namespace.ID
  var body: some View {
    let all = model.items(.caches), list = all.filter { $0.group == model.cacheGroup }.sorted { ($0.selectable ? 1 : 0, $0.bytes) > ($1.selectable ? 1 : 0, $1.bytes) }
    Band(page: .caches, title: "Caches", text: "Files that apps and tools can rebuild. Endod uses each tool's own clean command where one exists.", space: space)
    if model.phase != .done { NeedsScan() } else {
      HStack(alignment: .top, spacing: 12) {
        GroupList(options: Caches.groups.map { g in
          let l = all.filter { $0.group == g.0 && $0.selectable }
          return (g.0, g.1, size(model.bytes(l)), plural(l.count, "item"))
        }, current: model.cacheGroup) { model.cacheGroup = $0; model.info = nil }
        VStack(alignment: .leading, spacing: 10) {
          if list.isEmpty { Empty(title: "Nothing here", text: "Tools appear here by themselves when you install them.") {} }
          else { Rows(data: list) { SelectAll(items: list) } row: { ItemRow(item: $0) } }
          if model.findings?.fullAccess == false && (model.cacheGroup == "web" || model.cacheGroup == "system") { AccessNote() }
        }
      }
    }
  }
}

struct AccessNote: View {
  @Environment(Model.self) private var model
  var body: some View {
    Note(title: "Some folders are private", text: "Safari, the Trash and a few others only show up with Full Disk Access. Everything else works without it.") {
      Button("Open Settings") { model.open("com.apple.settings.PrivacySecurity.extension?Privacy_AllFiles") }.buttonStyle(Pill())
    }
  }
}

struct ProjectsPage: View {
  @Environment(Model.self) private var model
  @Environment(\.theme) private var theme
  let space: Namespace.ID
  var body: some View {
    @Bindable var model = model
    let all = model.items(.projects), list = model.projects, kept = all.filter { $0.locked != nil }
    Band(page: .projects, title: "node_modules", text: "Every project on its own line. These folders come back with one install, so old projects don't need to keep them.", space: space)
    if model.phase != .done { NeedsScan() } else {
      HStack {
        Tabs(options: [(0, "All"), (3, "3+ months"), (6, "6+ months"), (12, "1+ year")].map { n, t in ("\(n)", t, "\(all.filter { $0.locked == nil && $0.months >= n }.count)") }, current: "\(model.minimumAge)") { model.minimumAge = Int($0)!; model.info = nil; model.summarize() }
        Spacer()
        TextField("Filter by name or folder", text: $model.word).textFieldStyle(.plain).padding(.horizontal, 13).frame(width: 190, height: 34).background(theme.card, in: .capsule)
      }
      HStack(spacing: 12) {
        Text("Sort by").foregroundStyle(theme.dim)
        ForEach([("size", "Size"), ("age", "Oldest"), ("name", "Name")], id: \.0) { id, name in
          Button(name) { withAnimation(.smoothly) { model.sort = id } }.buttonStyle(Plain()).fontWeight(model.sort == id ? .semibold : .regular).foregroundStyle(model.sort == id ? theme.ink : theme.dim)
        }
      }.font(.system(size: 12)).padding(.leading, 4)
      if list.isEmpty { Empty(title: "No projects match", text: model.word.isEmpty ? "No project is that old." : "Nothing here contains \"\(model.word)\".") { Button("Show all projects") { model.word = ""; model.minimumAge = 0 }.buttonStyle(Pill()) } }
      else { Rows(data: list) { SelectAll(items: list, note: "Last changed") } row: { ItemRow(item: $0) } }
      if !kept.isEmpty {
        Text("Kept for safety").font(.system(size: 14, weight: .semibold)).padding(.top, 8)
        Rows(data: kept) {} row: { ItemRow(item: $0) }
      }
    }
  }
}

struct FilesPage: View {
  @Environment(Model.self) private var model
  let space: Namespace.ID
  var body: some View {
    let all = model.items(.files), list = all.filter { $0.group == model.fileTab }
    Band(page: .files, title: "Large and forgotten files", text: "These are your own files, so nothing is selected for you. Everything goes to the Trash, and one copy of a duplicate always stays.", space: space)
    if model.pending(.files) || model.phase != .done { if model.phase == .done { Empty(title: "Comparing files", text: "Endod compares copies byte by byte, so this takes a few more seconds.", busy: true) {} } else { NeedsScan() } } else {
      Tabs(options: [("large", "Large"), ("copies", "Exact copies"), ("downloads", "Old downloads")].map { id, t in (id, t, size(model.bytes(all.filter { $0.group == id }))) }, current: model.fileTab) { model.fileTab = $0; model.info = nil }
      if list.isEmpty { Empty(title: "Nothing here", text: "Endod looks for files over 500 MB, exact copies over 50 MB, and downloads untouched for 90 days.") {} }
      else { Rows(data: list) { SelectAll(items: list, note: model.fileTab == "copies" ? "" : "Last used") } row: { ItemRow(item: $0) } }
    }
  }
}

struct AppsPage: View {
  @Environment(Model.self) private var model
  @Environment(\.theme) private var theme
  let space: Namespace.ID
  var body: some View {
    @Bindable var model = model
    let all = model.items(.apps), group = all.filter { $0.group == model.appTab }
    let list = group.filter { model.appWord.isEmpty || ($0.name + $0.detail).localizedCaseInsensitiveContains(model.appWord) }
      .sorted { model.appSort == "name" ? $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending : model.appSort == "age" ? $0.months > $1.months : $0.bytes > $1.bytes }
    Band(page: .apps, title: "Uninstall apps", text: "Endod removes an app together with its settings, data and background items. Open an app to choose each file, or to reset it without removing it.", space: space)
    if model.phase != .done { NeedsScan() }
    else if model.pending(.apps) { Empty(title: "Measuring your apps", text: "This takes a few more seconds.", busy: true) {} }
    else {
      HStack {
        Tabs(options: [("installed", "Installed"), ("left", "Left behind")].map { id, t in (id, t, "\(all.filter { $0.group == id }.count)") }, current: model.appTab) { model.appTab = $0; model.info = nil }
        Spacer()
        TextField("Filter by name", text: $model.appWord).textFieldStyle(.plain).padding(.horizontal, 13).frame(width: 170, height: 34).background(theme.card, in: .capsule)
      }
      HStack(spacing: 12) {
        Text("Sort by").foregroundStyle(theme.dim)
        ForEach(model.appTab == "installed" ? [("size", "Size"), ("age", "Last used"), ("name", "Name")] : [("size", "Size"), ("name", "Name")], id: \.0) { id, name in
          Button(name) { withAnimation(.smoothly) { model.appSort = id } }.buttonStyle(Plain()).fontWeight(model.appSort == id ? .semibold : .regular).foregroundStyle(model.appSort == id ? theme.ink : theme.dim)
        }
      }.font(.system(size: 12)).padding(.leading, 4)
      if list.isEmpty { Empty(title: model.appWord.isEmpty ? "Nothing left behind" : "No apps match", text: model.appWord.isEmpty ? "Every app folder belongs to an app that is still here." : "Nothing here contains \"\(model.appWord)\".") {} }
      else { Rows(data: list) { if model.appTab == "left" { SelectAll(items: list) } } row: { ItemRow(item: $0) } }
    }
  }
}

// MARK: - Control pages

struct AIPage: View {
  @Environment(Model.self) private var model
  @State private var narrow = false
  let space: Namespace.ID
  var body: some View {
    let features = Intelligence.features, off = model.aiOff.count, half = narrow ? features.count : (features.count + 1) / 2
    Band(page: .ai, title: off == 0 ? "\(features.count) AI features are on" : off == features.count ? "Apple Intelligence is off" : "\(off) of \(features.count) features are off", text: "Turn them all off, or keep the ones you like. You approve one profile in System Settings, and you can undo it any time.", space: space)
    if features.isEmpty { Empty(title: "Not on this Mac", text: "Apple Intelligence needs macOS 15.1 or later.") {} } else {
      HStack(alignment: .top, spacing: 12) {
        ForEach([Array(features.prefix(half)), Array(features.dropFirst(half))].filter { !$0.isEmpty }, id: \.first?.id) { list in
          Rows(data: list) {} row: { f in
            let wanted = !model.aiDraft.contains(f.id), now = !model.aiOff.contains(f.id)
            SwitchRow(name: f.name, tag: wanted != now ? "Not approved" : "", info: .ai(f.id), on: wanted) { on in
              if on { model.aiDraft.remove(f.id) } else { model.aiDraft.insert(f.id) }
            }
          }
        }
      }
      ModelsCard().onGeometryChange(for: Bool.self) { $0.size.width < 700 } action: { narrow = $0 }
    }
  }
}

struct ModelsCard: View {
  @Environment(Model.self) private var model
  @Environment(\.theme) private var theme
  var body: some View {
    let total = model.models.reduce(0) { $0 + ($1.bytes ?? 0) }, hidden = model.models.contains { $0.waiting > 0 || $0.bytes == nil }, can = !model.unusedModels.isEmpty
    VStack(alignment: .leading, spacing: 12) {
      HStack(alignment: .top, spacing: 14) {
        VStack(alignment: .leading, spacing: 3) {
          Text("AI models: \(hidden ? "at least " : "")\(size(total))").font(.system(size: 13, weight: .semibold)).contentTransition(.numericText())
          Text(can ? "No feature needs these any more, and new downloads are blocked." : "Turn features off first. Models that another feature still uses stay, because macOS would download them again.")
            .font(.system(size: 12)).foregroundStyle(theme.dim).fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: 0)
        if model.busy == "models" { HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Deleting") }.frame(height: 32) }
        else { Button("Delete models") { model.deleteModels() }.buttonStyle(Pill(main: can)).disabled(!can) }
      }
      Facts2(rows: model.models.map { m in
        (m.model.name, m.waiting > 0 ? (model.unusedModels.contains { $0.id == m.model.id } ? "macOS still has to clear \(plural(m.waiting, "folder"))" : "\(plural(m.waiting, "folder")), macOS hides the size") : m.bytes.map { $0 == 0 ? "None" : size($0) } ?? "macOS didn't answer")
      })
    }.padding(16).card()
  }
}

struct StartupPage: View {
  @Environment(Model.self) private var model
  let space: Namespace.ID
  var body: some View {
    let left = model.items(.leftovers)
    Band(page: .startup, title: "Startup", text: "What runs in the background without asking. Open an item to see every file behind it and when it starts.", space: space)
    Tabs(options: [("items", "Background items", "\(model.groups.reduce(0) { $0 + $1.jobs.count })"), ("left", "Leftovers", model.phase == .done ? "\(left.count)" : "?")], current: model.startupTab) { model.startupTab = $0; model.info = nil }
    if model.startupTab == "items" {
      if model.groups.isEmpty { Empty(title: "Nothing starts by itself", text: "No app has added a background item.") {} }
      else {
        Rows(data: model.groups) {} row: { g in
          SwitchRow(name: g.name, detail: plural(g.jobs.count, "item"), tag: model.busy == g.id ? "Working" : g.vpn ? "VPN" : g.needsPassword ? "Asks for password" : "", warn: g.vpn, info: .startup(g.id), on: g.enabled) { model.set(g, $0) }
        }
      }
      Note(text: "Some apps add themselves in a way only macOS can list. You'll find those in Login Items.") { Button("Open Login Items") { model.open("com.apple.LoginItems-Settings.extension") }.buttonStyle(Pill()) }
    } else if model.phase != .done { NeedsScan() }
    else if left.isEmpty { Empty(title: "No leftovers", text: "Every background item belongs to a program that is still here.") {} }
    else { Rows(data: left) { SelectAll(items: left) } row: { ItemRow(item: $0) } }
  }
}

struct GuardPage: View {
  @Environment(Model.self) private var model
  @Environment(\.theme) private var theme
  let space: Namespace.ID
  var body: some View {
    let good = model.checks.filter { $0.good != false }.count
    Band(page: .guardian, title: model.checks.isEmpty ? "Checking" : good == model.checks.count ? "All \(good) checks pass" : "\(good) of \(model.checks.count) checks pass", text: "The protection already built into macOS. This isn't an antivirus, and Endod never reads what's inside your keys.", space: space)
    Rows(data: model.checks) {} row: { CheckRow(check: $0) }
  }
}
struct CheckRow: View {
  @Environment(Model.self) private var model
  @Environment(\.theme) private var theme
  let check: Guard.Check
  @State private var over = false
  var body: some View {
    let bad = check.good == false
    HStack(spacing: 12) {
      Image(systemName: bad ? "exclamationmark" : check.good == nil ? "questionmark" : "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(bad ? theme.warn : theme.accent).frame(width: 18)
      VStack(alignment: .leading, spacing: 1) { Text(check.name).font(.system(size: 13, weight: .medium)); Text(check.detail).font(.system(size: 11)).foregroundStyle(theme.dim) }
      Spacer()
      Text(check.label).font(.system(size: 12)).foregroundStyle(bad ? theme.warn : theme.dim)
      Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(theme.dim)
    }
    .padding(.horizontal, 14).frame(height: 48).background(model.info == .check(check.id) ? theme.accent.opacity(0.13) : over ? theme.well.opacity(0.7) : .clear)
    .contentShape(.rect).pointer(.hand).onTapGesture { model.show(.check(check.id)) }.onHover { over = $0 }
  }
}

struct TweaksPage: View {
  @Environment(Model.self) private var model
  let space: Namespace.ID
  var body: some View {
    Band(page: .tweaks, title: "Tweaks", text: "\(Tweaks.all.count) macOS settings that are hard to find or have no switch at all. The old value is saved before each change.", space: space)
    HStack(alignment: .top, spacing: 12) {
      GroupList(options: Tweaks.groups.map { g in let l = Tweaks.all.filter { $0.group == g }; return (g, g, "\(l.filter(model.isOn).count) of \(l.count)", "") }, current: model.tweakGroup) { model.tweakGroup = $0; model.info = nil }
      VStack(spacing: 12) {
        Rows(data: Tweaks.all.filter { $0.group == model.tweakGroup }) {} row: { t in
          SwitchRow(name: t.name, detail: t.detail, tag: t.usesProfile && model.isOn(t) != model.tweaksOn.contains(t.id) ? "Not approved" : "", info: .tweak(t.id), on: model.isOn(t)) { model.set(t, $0) }
        }
        if model.tweakGroup == "Privacy" { Note(text: "macOS only accepts these through a profile. Choose what you want, then press Approve changes below.") {} }
      }
    }
  }
}

struct AutopilotPage: View {
  @Environment(Model.self) private var model
  @Environment(\.theme) private var theme
  let space: Namespace.ID
  var body: some View {
    @Bindable var model = model
    Band(page: .autopilot, title: "Autopilot", text: "Let Endod keep things tidy. Everything is off until you turn it on. Open an item to choose when it runs.", space: space)
    Rows(data: Autopilot.Job.allCases) {} row: { j in
      SwitchRow(name: j.name, detail: (j == .sweep ? "\(Calendar.current.weekdaySymbols[model.settings.sweepDay - 1]) at \(model.settings.sweepHour):00. " : j == .low ? "Below \(model.settings.lowLimit) GB free. " : "") + j.detail, info: .autopilot(j), on: model.jobsOn.contains(j)) { model.set(j, $0) }
    }
    MenuBarSwitch().card()
  }
}
struct MenuBarSwitch: View {
  @AppStorage("menuBar") private var menuBar = false
  @Environment(\.theme) private var theme
  var body: some View {
    HStack {
      VStack(alignment: .leading, spacing: 1) { Text("Show Endod in the menu bar").font(.system(size: 13, weight: .medium)); Text("Free space and what is ready to clean, while Endod is open.").font(.system(size: 11.5)).foregroundStyle(theme.dim) }
      Spacer()
      Toggle("Show Endod in the menu bar", isOn: $menuBar).toggleStyle(Switch()).labelsHidden()
    }.padding(.horizontal, 14).padding(.vertical, 11)
  }
}

struct HistoryPage: View {
  @Environment(Model.self) private var model
  @Environment(\.theme) private var theme
  let space: Namespace.ID
  var body: some View {
    Band(page: .history, title: "History", text: "Everything Endod changed, newest first. Settings and trashed files can be put back. Deleted caches rebuild themselves.", space: space)
    if model.entries.isEmpty { Empty(title: "No changes yet", text: "When you clean something or change a setting, it shows up here.") { Button("Choose caches") { model.go(.caches) }.buttonStyle(Pill()) } }
    else {
      Rows(data: model.entries) {} row: { e in
        HStack(spacing: 12) {
          VStack(alignment: .leading, spacing: 1) { Text(e.title).font(.system(size: 13, weight: .medium)); Text([e.bytes > 0 ? size(e.bytes) : "", e.detail].filter { !$0.isEmpty }.joined(separator: ", ")).font(.system(size: 11)).foregroundStyle(theme.dim).lineLimit(1) }
          Spacer()
          Text(e.undone ? "Put back" : e.date.formatted(.relative(presentation: .named))).font(.system(size: 12)).foregroundStyle(theme.dim)
          if e.canUndo { Button(e.moved.isEmpty ? "Undo" : "Put back") { model.undo(e) }.buttonStyle(Pill()) }
          Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(theme.dim)
        }.padding(.horizontal, 14).frame(height: 50).background(model.info == .entry(e.id) ? theme.accent.opacity(0.13) : .clear).contentShape(.rect).pointer(.hand).onTapGesture { model.show(.entry(e.id)) }
      }
    }
  }
}

// MARK: - Disk map

struct MapPage: View {
  @Environment(Model.self) private var model
  @Environment(\.theme) private var theme
  @Environment(\.moving) private var moving
  @State private var origin: CGPoint?
  struct Entry: Identifiable { let id: String; let name: String; let bytes: Int64; let dir: Dir?; let item: Item? }

  var body: some View {
    let (dirs, items) = model.map()
    let entries = (dirs.map { Entry(id: $0.path, name: $0.name, bytes: $0.bytes, dir: $0, item: nil) } + items.map { Entry(id: $0.id, name: $0.name, bytes: $0.bytes, dir: nil, item: $0) }).sorted { $0.bytes > $1.bytes }
    VStack(alignment: .leading, spacing: 10) {
      crumbs(entries.reduce(0) { $0 + $1.bytes })
      if model.findings == nil { NeedsScan(); Spacer() } else {
        HStack(alignment: .top, spacing: 12) {
          ScrollView { Rows(data: entries) {} row: { row($0) }.padding(.bottom, 14) }.scrollClipDisabled().frame(width: 360)
          GeometryReader { g in
            BubbleStage(soap: model.soap, specs: pack(Array(entries.prefix(40)), g.size).map { p in
              Soap.Spec(id: p.entry.id, x: p.x, y: p.y, r: p.r, kind: p.entry.dir != nil ? .folder : p.entry.item?.selectable == true ? .file : .locked, gold: p.entry.item.map { model.selected.contains($0.id) ? 1 : 0 } ?? 0, title: p.entry.name, note: size(p.entry.bytes))
            }, key: model.mapPath, origin: origin) { hit in if let e = entries.first(where: { $0.id == hit.id }) { tap(e) } }
          }.frame(maxWidth: .infinity, maxHeight: 560)
        }
      }
    }.padding(EdgeInsets(top: 2, leading: 10, bottom: 14, trailing: 18))
  }

  private func tap(_ e: Entry) {
    if let dir = e.dir {
      // The bubble pops first, then its contents float out of the same spot.
      origin = model.soap.place(e.id)
      model.soap.pop(e.id)
      Task {
        if moving { try? await Task.sleep(for: .seconds(0.26)) }
        withAnimation(.smoothly) { model.mapPath = dir.path; model.info = nil }
      }
    } else if let item = e.item { model.toggle(item) }
  }
  private func row(_ e: Entry) -> some View {
    Group {
      if let item = e.item {
        // The name gets its own line here, because the list shares the page with the bubbles.
        ItemRow(item: { var i = item; i.detail = item.locked ?? item.tag; i.tag = ""; return i }(), showTag: false)
      } else {
        Button { tap(e) } label: {
          HStack(spacing: 12) {
            Image(systemName: "folder").foregroundStyle(theme.accent).frame(width: 17)
            Text(e.name).lineLimit(1).truncationMode(.middle); Spacer(minLength: 6)
            Text(size(e.bytes)).fontWeight(.semibold).monospacedDigit()
            Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(theme.dim)
          }.padding(.horizontal, 14).frame(height: 38).contentShape(.rect)
        }.buttonStyle(Plain())
      }
    }
  }
  private func crumbs(_ total: Int64) -> some View {
    let parts = model.mapPath == home ? [] : model.mapPath.dropFirst(home.count + 1).split(separator: "/").map(String.init)
    return HStack(spacing: 7) {
      Button("Home") { withAnimation(.smoothly) { model.mapPath = home } }.buttonStyle(Plain()).fontWeight(parts.isEmpty ? .semibold : .regular)
      ForEach(Array(parts.enumerated()), id: \.offset) { i, name in
        Text("/").foregroundStyle(theme.dim)
        Button(name) { withAnimation(.smoothly) { model.mapPath = home + "/" + parts.prefix(i + 1).joined(separator: "/") } }.buttonStyle(Plain()).fontWeight(i == parts.count - 1 ? .semibold : .regular).lineLimit(1)
      }
      Spacer()
      if !parts.isEmpty, case let item = Engine.mapItem(model.mapPath, total), item.locked == nil, total > 0 {
        Button("Move this folder to Trash") { model.review([item]) }.buttonStyle(Pill())
      }
      Text(size(total)).foregroundStyle(theme.dim).monospacedDigit()
    }.frame(height: 32).padding(.horizontal, 6)
  }

  // Biggest in the middle, each next one as close to it as it fits.
  struct Placed { let entry: Entry; var x, y, r: Double }
  private func pack(_ list: [Entry], _ area: CGSize) -> [Placed] {
    guard let first = list.first, area.width > 60, area.height > 60 else { return [] }
    let most = Double(max(1, first.bytes)), gap = 0.04 * sqrt(most), w = Double(area.width), h = Double(area.height)
    var out: [Placed] = []
    for e in list {
      let r = sqrt(max(Double(e.bytes), most * 0.02)) + gap
      if out.isEmpty { out.append(Placed(entry: e, x: 0, y: 0, r: r)); continue }
      var best: (Double, Double, Double)?
      for a in out { for k in 0..<60 {
        let q = Double(k) / 60 * .pi * 2, x = a.x + cos(q) * (a.r + r), y = a.y + sin(q) * (a.r + r)
        let d = hypot(x * h / w * 1.1, y)
        if let b = best, b.0 <= d { continue }
        if out.contains(where: { hypot($0.x - x, $0.y - y) < $0.r + r - 0.001 * r }) { continue }
        best = (d, x, y)
      } }
      if let best { out.append(Placed(entry: e, x: best.1, y: best.2, r: r)) }
    }
    let l = out.map { $0.x - $0.r }.min()!, rr = out.map { $0.x + $0.r }.max()!, t = out.map { $0.y - $0.r }.min()!, b = out.map { $0.y + $0.r }.max()!
    let s = min((w - 28) / (rr - l), (h - 28) / (b - t), min(w, h) * 0.32 / out[0].r)
    return out.map { Placed(entry: $0.entry, x: w / 2 + ($0.x - (l + rr) / 2) * s, y: h / 2 + ($0.y - (t + b) / 2) * s, r: max(2, ($0.r - gap) * s)) }
  }
}
