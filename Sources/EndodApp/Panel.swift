import EndodCore
import SwiftUI

/// The right side: a dark stats bar, then the list or the details, then the main button.
struct Panel: View {
  @Environment(Model.self) private var model
  var body: some View {
    let p = model.page
    VStack(spacing: 0) {
      Stats().id(p)
      VStack(alignment: .leading, spacing: 0) {
        if model.sheet == .cleaning, let job = model.job { Spacer(minLength: 0); Working(job: job) }
        else if let info = model.info, info != .selection { Detail(info: info) }
        else { PageBody(page: p) }
      }
      .padding(EdgeInsets(top: 16, leading: 22, bottom: 16, trailing: 22)).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .id("\(p.rawValue) \(model.info == nil)")
    }
    .frame(width: 421, height: 716).background(Ink.paper3.color).foregroundStyle(Ink.ink.color)
  }

  /// The short value next to a page in the sidebar and on the Overview tiles.
  static func value(_ m: Model, _ p: Page) -> String {
    func gb(_ s: EndodCore.Section) -> String { m.phase == .done ? size(m.bytes(m.items(s).filter(\.selectable))) : "…" }
    switch p {
    case .overview: return m.phase == .done ? size(m.bytes(m.everywhere)) : ""
    case .caches: return gb(.caches)
    case .projects: return gb(.projects)
    case .files: return m.pending(.files) ? "…" : gb(.files)
    case .apps: return m.pending(.apps) ? "…" : gb(.apps)
    case .map: return m.findings.map { size($0.scan.root.bytes) } ?? "…"
    case .ai: return "\(Intelligence.features.count - m.aiOff.count) on"
    case .startup: return "\(m.groups.filter(\.enabled).count) on"
    case .guardian: return m.checks.isEmpty ? "…" : "\(m.checks.filter { $0.good != false }.count) of \(m.checks.count)"
    case .tweaks: return "\(m.tweaksOn.count) on"
    case .autopilot: return "\(m.jobsOn.count) on"
    case .history: return "\(m.entries.filter(\.canUndo).count)"
    }
  }
}

/// How the parts of a panel arrive, different for each page.
struct Enter: ViewModifier {
  let page: Page
  let n: Int
  @Environment(\.moving) private var moving
  @State private var shown = false
  func body(content: Content) -> some View {
    content
  }
  static func kind(_ p: Page) -> String {
    switch p { case .overview, .autopilot: "rise"; case .caches, .guardian: "drop"; case .projects: "pop"; case .files, .startup: "slide"; case .map: "zoom"; case .apps: "spin"; case .ai, .history: "curtain"; case .tweaks: "flip" }
  }
  struct Arrive: ViewModifier, Animatable {
    let kind: String
    var u: Double
    var animatableData: Double { get { u } set { u = newValue } }
    func body(content: Content) -> some View {
      let v = 1 - u
      switch kind {
      case "drop": content.offset(y: -60 * v).opacity(min(1, u * 1.6))
      case "pop": content.scaleEffect(0.6 + 0.4 * u).opacity(min(1, u * 1.6))
      case "slide": content.offset(x: 90 * v).rotation3DEffect(.degrees(12 * v), axis: (0, 1, 0)).opacity(min(1, u * 1.6))
      case "zoom": content.scaleEffect(1 + 0.4 * v).blur(radius: 3 * v).opacity(u)
      case "spin": content.rotationEffect(.degrees(-8 * v)).offset(y: 30 * v).opacity(min(1, u * 1.6))
      case "curtain": content.scaleEffect(x: 1, y: max(0.01, u), anchor: .top).opacity(min(1, u * 1.6))
      case "flip": content.rotation3DEffect(.degrees(-90 * v), axis: (1, 0, 0), anchor: .top, perspective: 0.6).opacity(min(1, u * 1.6))
      default: content.offset(y: 40 * v).opacity(min(1, u * 1.6))
      }
    }
  }
}
extension View { func enter(_ page: Page, _ n: Int) -> some View { modifier(Enter(page: page, n: n)) } }

/// A number that counts up when the page opens.
struct Count: View, Animatable {
  var value: Double
  let decimals: Int
  var animatableData: Double { get { value } set { value = newValue } }
  var body: some View { Text(String(format: "%.\(decimals)f", value)) }
}
struct CountUp: View {
  let text: String
  @Environment(\.moving) private var moving
  @State private var shown = false
  var body: some View {
    let num = Double(text.prefix { $0.isNumber || $0 == "." })
    if let num, text.first?.isNumber == true, !text.contains(":") {
      let decimals = text.contains(".") ? 1 : 0, rest = String(text.dropFirst(text.prefix { $0.isNumber || $0 == "." || $0 == "," }.count))
      HStack(alignment: .firstTextBaseline, spacing: 0) { Count(value: shown || !moving ? num : 0, decimals: decimals); Text(rest) }
        .onAppear { withAnimation(.easeOut(duration: 0.65)) { shown = true } }
    } else { Text(text) }
  }
}

struct Stats: View {
  @Environment(Model.self) private var model
  var body: some View {
    HStack(alignment: .top, spacing: 8) {
      ForEach(Array(cells.enumerated()), id: \.offset) { n, c in
        VStack(alignment: .leading, spacing: 6) {
          Text.label(c.0, 10).foregroundStyle(Ink.desk.color)
          HStack(alignment: .firstTextBaseline, spacing: 4) {
            CountUp(text: c.1).font(.disp(42)).foregroundStyle((c.3 ? Ink.go : Ink.paper).color).lineLimit(1).minimumScaleFactor(0.5)
            if !c.2.isEmpty { Text(c.2).font(.system(size: 12, weight: .semibold)).foregroundStyle(Ink.paper.color) }
          }
        }
        .frame(width: n == 0 ? 142 : 109.5, alignment: .leading).enter(model.page, n)
      }
    }
    .padding(EdgeInsets(top: 15, leading: 22, bottom: 14, trailing: 22)).background(Ink.ink.color)
  }
  private func split(_ s: String) -> (String, String) { let p = s.split(separator: " ", maxSplits: 1).map(String.init); return (p.first ?? "", p.count > 1 ? p[1] : "") }
  private var cells: [(String, String, String, Bool)] {
    let m = model, free = split(size(m.free))
    switch m.page {
    case .overview:
      let can = split(size(m.bytes(m.everywhere)))
      return [("Free now", free.0, free.1, false), ("Can go", m.phase == .done ? can.0 : "…", m.phase == .done ? can.1 : "", true), ("Scanned", m.phase == .scanning ? "now" : m.findings.map { String(format: "%.0f", $0.scan.seconds) } ?? "–", m.phase == .done ? "s" : "", false)]
    case .map:
      let (dirs, items) = m.map(), here = split(size(dirs.reduce(0) { $0 + $1.bytes } + items.reduce(0) { $0 + $1.bytes })), chosen = split(size(m.bytes(m.picked)))
      return [("Here", here.0, here.1, false), ("Chosen", chosen.0, chosen.1, true), ("Free", free.0, free.1, false)]
    case .caches, .projects, .files, .apps:
      let chosen = split(size(m.bytes(m.picked))), found = m.items(m.page.section!).filter(\.selectable).count
      return m.page == .apps ? [("Chosen", "\(m.picked.count)", m.picked.count == 1 ? "app" : "apps", true), ("Found", "\(found)", "", false), ("Free", free.0, free.1, false)]
        : [("Chosen", chosen.0, chosen.1, true), ("Found", "\(found)", "", false), ("Free", free.0, free.1, false)]
    case .guardian:
      let ok = m.checks.filter { $0.good != false }.count
      return [("Right", "\(ok)", "of \(m.checks.count)", false), ("To fix", "\(m.checks.count - ok)", "", true), ("Reads keys", "No", "", false)]
    case .history: return [("Changes", "\(m.entries.count)", "", false), ("Can go back", "\(m.entries.filter(\.canUndo).count)", "", true), ("Free", free.0, free.1, false)]
    case .ai:
      let on = Intelligence.features.count - m.aiOff.count, total = split(size(m.models.reduce(0) { $0 + ($1.bytes ?? 0) }))
      return [("On", "\(on)", "", false), ("Off", "\(m.aiOff.count)", "", false), ("Models", total.0, total.1, true)]
    case .startup:
      let on = m.groups.filter(\.enabled).count
      return [("On", "\(on)", "", false), ("Off", "\(m.groups.count - on)", "", false), ("In all", "\(m.groups.count)", "", false)]
    case .tweaks:
      return [("On", "\(m.tweaksOn.count)", "", false), ("Off", "\(Tweaks.all.count - m.tweaksOn.count)", "", false), ("In all", "\(Tweaks.all.count)", "", false)]
    case .autopilot:
      return [("On", "\(m.jobsOn.count)", "", false), ("Off", "\(Autopilot.Job.allCases.count - m.jobsOn.count)", "", false), ("Internet", "No", "", false)]
    }
  }
}

// MARK: - Page bodies

struct Lead: View {
  let text: String
  var body: some View { Text(text).font(.system(size: 14.5)).foregroundStyle(Ink.soft.color).frame(maxWidth: 370, alignment: .leading).fixedSize(horizontal: false, vertical: true) }
}

struct PageBody: View {
  @Environment(Model.self) private var model
  let page: Page
  @State private var aiTab = "features"
  var body: some View {
    @Bindable var model = model
    VStack(alignment: .leading, spacing: 0) {
      switch page {
      case .overview: OverviewBody()
      case .caches:
        Lead(text: "Files that apps and tools rebuild by themselves. Endod uses each tool's own clean command where there is one.").padding(.bottom, 14).enter(page, 3)
        Tabs(options: Caches.groups.map { ($0.0, short($0.0)) }, current: model.cacheGroup) { g in withAnimation(.smoothly) { model.cacheGroup = g; model.info = nil } }.padding(.bottom, 8).enter(page, 4)
        if model.phase != .done { NeedsScan() } else {
          if model.findings?.fullAccess == false && (model.cacheGroup == "web" || model.cacheGroup == "system") { AccessNote() }
          ItemList(items: model.cacheList, empty: "Tools appear here by themselves when you install them.")
          Foot()
        }
      case .projects:
        Lead(text: "node_modules, one for each project. They come back with one install, and your code and lockfile stay.").padding(.bottom, 14).enter(page, 3)
        Tabs(options: [("0", "All"), ("3", "3+ months"), ("6", "6+ months"), ("12", "1+ year")], current: "\(model.minimumAge)", sort: (sortName(model.sort), { cycle(&model.sort, ["size", "age", "name"]) })) { model.minimumAge = Int($0)!; model.info = nil }.padding(.bottom, 8).enter(page, 4)
        Filter(text: $model.word, hint: "Filter by name or folder").enter(page, 5)
        if model.phase != .done { NeedsScan() } else {
          ItemList(items: model.projects + model.items(.projects).filter { $0.locked != nil }, empty: model.word.isEmpty ? "No project is that old." : "Nothing here contains \"\(model.word)\".")
          Foot()
        }
      case .files:
        Lead(text: "The largest files, exact copies, and old downloads. These are yours, so nothing is chosen for you.").padding(.bottom, 14).enter(page, 3)
        Tabs(options: [("large", "Large"), ("copies", "Copies"), ("downloads", "Downloads")], current: model.fileTab) { model.fileTab = $0; model.info = nil }.padding(.bottom, 8).enter(page, 4)
        if model.phase != .done { NeedsScan() } else if model.pending(.files) { Busy(text: "Comparing copies byte by byte.") } else {
          ItemList(items: model.fileList, empty: "Endod looks for files over 500 MB, exact copies over 50 MB, and downloads untouched for 90 days.")
          Foot()
        }
      case .map: MapBody()
      case .apps:
        Lead(text: "An app leaves together with its settings, data and helpers. Open one to choose each file, or to reset it.").padding(.bottom, 14).enter(page, 3)
        Tabs(options: [("installed", "Installed"), ("left", "Left behind")], current: model.appTab, sort: (sortName(model.appSort), { cycle(&model.appSort, model.appTab == "installed" ? ["size", "age", "name"] : ["size", "name"]) })) { model.appTab = $0; model.info = nil }.padding(.bottom, 8).enter(page, 4)
        Filter(text: $model.appWord, hint: "Filter by name").enter(page, 5)
        if model.phase != .done { NeedsScan() } else if model.pending(.apps) { Busy(text: "Measuring your apps.") } else {
          ItemList(items: model.appList, empty: model.appWord.isEmpty ? "Every app folder belongs to an app that is still here." : "Nothing here contains \"\(model.appWord)\".")
          Foot()
        }
      case .ai:
        Lead(text: "Apple Intelligence features you can switch off, and the models on this Mac. You approve one profile in System Settings.").padding(.bottom, 14).enter(page, 3)
        Tabs(options: [("features", "Features"), ("models", "Models")], current: aiTab) { aiTab = $0 }.padding(.bottom, 8).enter(page, 4)
        if Intelligence.features.isEmpty { Lead(text: "Apple Intelligence needs macOS 15.1 or later.") } else if aiTab == "features" {
          Rows { ForEach(Array(Intelligence.features.enumerated()), id: \.element.id) { n, f in
            let want = !model.aiDraft.contains(f.id)
            SwitchRow(name: f.name, sub: want != !model.aiOff.contains(f.id) ? "Not approved yet" : f.detail, info: .ai(f.id), hot: "ai:" + f.id, on: want) { on in if on { model.aiDraft.remove(f.id) } else { model.aiDraft.insert(f.id) } }.enter(page, n + 5)
          } }
        } else {
          Rows { ForEach(Array(model.models.enumerated()), id: \.element.id) { n, s in
            Line(name: s.model.name, sub: s.waiting > 0 ? "\(plural(s.waiting, "folder")) macOS keeps" : "Model", value: s.bytes.map { size($0) } ?? "hidden", hot: "model:" + s.id).enter(page, n + 5)
          } }
        }
        AIFoot()
      case .startup:
        Lead(text: "What starts by itself when you log in. Turning one off doesn't remove the app.").padding(.bottom, 14).enter(page, 3)
        Tabs(options: [("items", "Background items"), ("left", "Leftovers")], current: model.startupTab) { model.startupTab = $0; model.info = nil }.padding(.bottom, 8).enter(page, 4)
        if model.startupTab == "items" {
          Rows { ForEach(Array(model.groups.enumerated()), id: \.element.id) { n, g in
            SwitchRow(name: g.name, sub: model.busy == g.id ? "Working" : g.vpn ? "VPN, \(plural(g.jobs.count, "item"))" : g.needsPassword ? "Asks for password" : plural(g.jobs.count, "item"), info: .startup(g.id), hot: "group:" + g.id, on: g.enabled) { model.set(g, $0) }.enter(page, n + 5)
          } }
          HStack { Lead(text: "Some apps start in a way only macOS lists."); Spacer(); Button("Login Items") { model.open("com.apple.LoginItems-Settings.extension") }.buttonStyle(Chunky(alt: true, small: true, size: 18)) }
        } else if model.phase != .done { NeedsScan() } else {
          ItemList(items: model.items(.leftovers), empty: "Every background item belongs to a program that is still here.")
          Foot()
        }
      case .guardian:
        Lead(text: "The protection already built into macOS. Endod reads the settings, never what is inside your keys.").padding(.bottom, 14).enter(page, 3)
        Rows { ForEach(Array(model.checks.enumerated()), id: \.element.id) { n, c in CheckRow(check: c).enter(page, n + 4) } }
        HStack { Lead(text: model.checks.allSatisfy { $0.good != false } ? "Everything is right." : "Open a check to see how to fix it."); Spacer(); Button("Check again") { model.refresh(); Sound.blip(500, 0.05, 800) }.buttonStyle(Chunky(alt: true, small: true, size: 18)) }
      case .tweaks:
        Lead(text: "\(Tweaks.all.count) settings that are hard to find. The old value is saved before each change.").padding(.bottom, 14).enter(page, 3)
        Tabs(options: Tweaks.groups.map { ($0, short($0)) }, current: model.tweakGroup) { model.tweakGroup = $0; model.info = nil }.padding(.bottom, 8).enter(page, 4)
        Rows { ForEach(Array(Tweaks.all.filter { $0.group == model.tweakGroup }.enumerated()), id: \.element.id) { n, t in
          SwitchRow(name: t.name, sub: t.usesProfile && model.isOn(t) != model.tweaksOn.contains(t.id) ? "Not approved yet" : t.detail, info: .tweak(t.id), hot: "tweak:" + t.id, on: model.isOn(t)) { model.set(t, $0) }.enter(page, n + 5)
        } }
        if model.profileWaiting { Button("▶ Approve changes") { model.offerProfile() }.buttonStyle(Chunky()) }
        else { Lead(text: model.tweakGroup == "Privacy" ? "macOS takes these only through a profile you approve." : "Every switch can go back.") }
      case .autopilot:
        Lead(text: "Small jobs that run without opening Endod. No internet, no administrator rights. Everything is off until you turn it on.").padding(.bottom, 14).enter(page, 3)
        Rows {
          ForEach(Array(Autopilot.Job.allCases.enumerated()), id: \.element.id) { n, j in
            SwitchRow(name: j.name, sub: j == .sweep ? "\(Calendar.current.weekdaySymbols[model.settings.sweepDay - 1]) at \(model.settings.sweepHour):00" : j == .low ? "Below \(model.settings.lowLimit) GB free" : j.detail, info: .autopilot(j), hot: "job:" + j.rawValue, on: model.jobsOn.contains(j)) { model.set(j, $0) }.enter(page, n + 4)
          }
          MenuBarRow().enter(page, 8)
        }
      case .history:
        Lead(text: "Everything Endod changed, newest first. What is in the Trash can go back where it was.").padding(.bottom, 14).enter(page, 3)
        if model.entries.isEmpty { Lead(text: "No changes yet. When you clean something or change a setting, it shows up here."); Spacer() }
        else { Rows { ForEach(Array(model.entries.enumerated()), id: \.element.id) { n, e in EntryRow(entry: e).enter(page, n + 4) } } }
        Lead(text: "Caches rebuild by themselves, so they have nothing to put back.")
      }
    }
  }
  private func short(_ id: String) -> String {
    ["dev": "Dev", "web": "Browsers", "xcode": "Xcode", "app": "Apps", "system": "System", "Developer": "Dev", "Dock and windows": "Dock", "Screenshots": "Shots"][id] ?? id
  }
  private func sortName(_ s: String) -> String { "By " + (s == "age" ? "age" : s) }
  private func cycle(_ v: inout String, _ all: [String]) { v = all[((all.firstIndex(of: v) ?? 0) + 1) % all.count]; Sound.blip(620, 0.03) }
}

struct OverviewBody: View {
  @Environment(Model.self) private var model
  var body: some View {
    let l = model.everywhere
    VStack(alignment: .leading, spacing: 0) {
      Lead(text: model.phase == .scanning ? "Endod only reads while it looks. Nothing changes."
        : model.phase == .idle ? "Scan to see what can go. It takes a few seconds, only reads, and never deletes."
        : l.isEmpty ? "Nothing is chosen. Open a page to choose what goes." : "\(plural(l.count, "thing")) chosen. The tomato parts of the cloths are what goes.").padding(.bottom, 14).enter(.overview, 3)
      Group {
        switch model.phase {
        case .scanning: HStack(spacing: 10) { Button("Reading…") {}.buttonStyle(Chunky()).disabled(true); Button("Stop") { model.stopScan() }.buttonStyle(Chunky(alt: true)) }
        case .idle: Button("▶ Scan this Mac") { model.scan() }.buttonStyle(Chunky())
        case .done: if l.isEmpty { Button("Scan again") { model.scan() }.buttonStyle(Chunky()) } else { Foot(list: l) }
        }
      }.enter(.overview, 4)
      LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
        ForEach(Array([Page.projects, .caches, .ai, .files, .apps, .map, .startup, .guardian].enumerated()), id: \.element) { n, p in
          Button { model.go(p) } label: {
            HStack(spacing: 9) { Image(systemName: p.symbol).font(.system(size: 14, weight: .bold)).frame(width: 18); Text(p.short).font(.system(size: 14, weight: .semibold)).lineLimit(1); Spacer(minLength: 2); Text(Panel.value(model, p)).font(.mono(11)).foregroundStyle(Ink.soft.color).lineLimit(1) }
              .padding(.horizontal, 10).frame(height: 50).background(Ink.paper3.color).overlay { Rectangle().strokeBorder(Ink.ink.color, lineWidth: 3) }
              .background { Ink.ink.color.offset(x: 3, y: 3) }.contentShape(.rect)
          }.buttonStyle(Press()).enter(.overview, n + 5)
        }
      }.padding(.top, 20)
      Spacer(minLength: 8)
      // Reads the disk again. Choices start fresh, because what was chosen may have changed.
      if model.phase == .done && !l.isEmpty {
        Button { model.scan() } label: { Label("Rescan", systemImage: "arrow.clockwise") }
          .buttonStyle(Chunky(alt: true))
          .help("Read the disk again. What you chose is cleared. Nothing is removed.").padding(.bottom, 12)
      }
      Text.label("Click a cloth to open it. Return cleans. ⌘R rescans.", 10).foregroundStyle(Ink.soft.color).frame(maxWidth: .infinity)
    }
  }
}

/// A tile or button that moves a little when pressed.
struct Press: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.offset(x: configuration.isPressed ? 2 : 0, y: configuration.isPressed ? 2 : 0).pointer(.hand)
  }
}

struct NeedsScan: View {
  @Environment(Model.self) private var model
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Lead(text: model.phase == .scanning ? "Reading your disk. This page fills in as soon as it's ready." : "Endod needs to look at your disk once. It only reads.")
      if model.phase == .idle { Button("▶ Scan this Mac") { model.scan() }.buttonStyle(Chunky()) }
    }.padding(.top, 12)
    Spacer(minLength: 0)
  }
}
struct Busy: View {
  let text: String
  var body: some View { HStack(spacing: 10) { ProgressView().controlSize(.small); Lead(text: text) }.padding(.top, 12); Spacer(minLength: 0) }
}
struct AccessNote: View {
  @Environment(Model.self) private var model
  var body: some View {
    HStack { Lead(text: "Safari and a few others need Full Disk Access."); Spacer(); Button("Settings") { model.open("com.apple.settings.PrivacySecurity.extension?Privacy_AllFiles") }.buttonStyle(Put()) }.padding(.bottom, 6)
  }
}
struct Filter: View {
  @Binding var text: String
  let hint: String
  var body: some View {
    TextField(hint, text: $text).textFieldStyle(.plain).font(.system(size: 13, weight: .medium)).padding(.horizontal, 10).frame(height: 30)
      .background(Ink.paper.color).overlay { Rectangle().strokeBorder(Ink.ink.color, lineWidth: 2) }.padding(.bottom, 8).pointer(.text)
  }
}

/// A list that only builds the rows on screen.
struct Rows<Content: View>: View {
  @ViewBuilder let content: Content
  var body: some View { ScrollView { LazyVStack(spacing: 0) { content }.padding(.horizontal, 6) }.padding(.horizontal, -6).scrollIndicators(.automatic).frame(maxHeight: .infinity).padding(.bottom, 12) }
}

struct ItemList: View {
  @Environment(Model.self) private var model
  let items: [Item]
  let empty: String
  var body: some View {
    if items.isEmpty { Lead(text: empty).padding(.top, 10); Spacer(minLength: 0) } else {
      let can = items.filter(\.selectable), on = can.filter { model.selected.contains($0.id) }
      Rows {
        if can.count > 1 {
          Button {
            if on.count == can.count { model.selected.subtract(can.map(\.id)) } else { model.selected.formUnion(can.map(\.id)) }
            model.summarize(); Sound.blip(on.count == can.count ? 330 : 660, 0.05)
          } label: {
            HStack(spacing: 6) { Box(on: on.count == can.count, mixed: !on.isEmpty && on.count < can.count).frame(width: 34); Text.label(on.isEmpty ? "Choose all \(can.count)" : "\(on.count) of \(can.count) chosen", 10).foregroundStyle(Ink.soft.color); Spacer(); Text(size(model.bytes(can))).font(.mono(12)).foregroundStyle(Ink.soft.color).padding(.trailing, 6) }
              .frame(height: 36).contentShape(.rect)
          }.buttonStyle(Plain())
          Dashes()
        }
        ForEach(Array(items.enumerated()), id: \.element.id) { n, i in ItemRow(item: i).enter(model.page, n + 5) }
      }
    }
  }
}

/// A row in a list: a box to choose it, its name, and its size. Clicking the name opens it.
struct ItemRow: View {
  @Environment(Model.self) private var model
  @Environment(Show.self) private var show
  let item: Item
  var body: some View {
    let on = model.selected.contains(item.id), hot = show.hot == item.id || model.info == .item(item.id)
    VStack(spacing: 0) {
      HStack(spacing: 0) {
        Button { act(model, Scenes.spec(model, item)) } label: { Box(on: on && item.selectable, off: !item.selectable).frame(width: 34, height: 42).contentShape(.rect) }
          .buttonStyle(Plain()).accessibilityLabel("Choose \(item.name)").accessibilityAddTraits(on ? .isSelected : []).disabled(!item.selectable)
        Button { model.show(.item(item.id)) } label: {
          HStack(spacing: 8) {
            if item.section == .apps, item.group != "left", let p = item.paths.first { AppIcon(path: p, side: 24) }
            Text(item.name).font(.system(size: 14, weight: .semibold)).lineLimit(1).truncationMode(.middle).layoutPriority(1)
            Text(item.locked ?? (item.section == .projects ? item.tag : item.detail.isEmpty ? item.tag : item.detail)).font(.system(size: 12.5)).foregroundStyle((item.caution || item.locked != nil ? Ink.go2 : Ink.soft).color).lineLimit(1).truncationMode(.middle)
            Spacer(minLength: 4)
            Text(item.tag == "Size unknown" ? "?" : size(model.chosen(item).bytes)).font(.mono(12.5)).lineLimit(1).padding(.horizontal, 6)
          }.padding(.leading, 6).frame(height: 42).contentShape(.rect)
        }.buttonStyle(Plain())
      }
      .background(hot ? Ink.paper.color : .clear)
      Dashes()
    }
    .onHover { show.hot = $0 ? item.id : show.hot == item.id ? nil : show.hot }
    .contextMenu { if let p = item.paths.first { Button("Show in Finder") { model.reveal(p) } } }
  }
}

struct AppIcon: View {
  let path: String
  var side: CGFloat = 28
  @State private var image: NSImage?
  var body: some View {
    ZStack { if let image { Image(nsImage: image).resizable() } }.frame(width: side, height: side)
      .task(id: path) { let p = path; image = await Task.detached { NSWorkspace.shared.icon(forFile: p) }.value }
      .accessibilityHidden(true)
  }
}

struct SwitchRow: View {
  @Environment(Model.self) private var model
  @Environment(Show.self) private var show
  let name: String
  var sub = ""
  let info: Model.Info
  let hot: String
  let on: Bool
  let set: (Bool) -> Void
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 8) {
        Button { model.show(info) } label: {
          VStack(alignment: .leading, spacing: 1) {
            Text(name).font(.system(size: 14, weight: .semibold)).lineLimit(1)
            if !sub.isEmpty { Text(sub).font(.system(size: 12)).foregroundStyle(Ink.soft.color).lineLimit(1) }
          }.frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).padding(.leading, 6).contentShape(.rect)
        }.buttonStyle(Plain())
        Toggle(name, isOn: Binding(get: { on }, set: { v in set(v); Sound.blip(v ? 520 : 400, 0.07, v ? 780 : 240) })).toggleStyle(Sw()).labelsHidden().padding(.trailing, 4)
      }
      .background(show.hot == hot || model.info == info ? Ink.paper.color : .clear)
      Dashes()
    }.onHover { show.hot = $0 ? hot : show.hot == hot ? nil : show.hot }
  }
}

/// A row with a name, a note and a value, and nothing to switch.
struct Line: View {
  @Environment(Show.self) private var show
  let name: String
  let sub: String
  let value: String
  let hot: String
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 8) { Text(name).font(.system(size: 14, weight: .semibold)).lineLimit(1); Text(sub).font(.system(size: 12.5)).foregroundStyle(Ink.soft.color).lineLimit(1); Spacer(); Text(value).font(.mono(12.5)) }
        .padding(.horizontal, 6).frame(height: 44).background(show.hot == hot ? Ink.paper.color : .clear)
      Dashes()
    }.onHover { show.hot = $0 ? hot : show.hot == hot ? nil : show.hot }
  }
}

struct CheckRow: View {
  @Environment(Model.self) private var model
  @Environment(Show.self) private var show
  let check: Guard.Check
  var body: some View {
    let bad = check.good == false, hot = "check:" + check.id
    VStack(spacing: 0) {
      HStack(spacing: 8) {
        Button { model.show(.check(check.id)) } label: {
          HStack(spacing: 8) {
            Text(check.name).font(.system(size: 14, weight: .semibold)).lineLimit(1)
            Text(check.label).font(.system(size: 12.5)).foregroundStyle((bad ? Ink.go2 : Ink.soft).color).lineLimit(1)
            Spacer(minLength: 4)
          }.padding(.leading, 6).frame(height: 44).contentShape(.rect)
        }.buttonStyle(Plain())
        if bad && check.id == "firewall" { Button("Fix") { model.firewall(); Sound.tune() }.buttonStyle(Put()).padding(.trailing, 4) }
        if bad && check.id == "touchid" { Button("Turn on") { model.touchForSudo(true); Sound.tune() }.buttonStyle(Put()).padding(.trailing, 4) }
        else if bad { Button("How") { model.show(.check(check.id)) }.buttonStyle(Put()).padding(.trailing, 4) }
      }
      .background(show.hot == hot || model.info == .check(check.id) ? Ink.paper.color : .clear)
      Dashes()
    }.onHover { show.hot = $0 ? hot : show.hot == hot ? nil : show.hot }
  }
}

struct EntryRow: View {
  @Environment(Model.self) private var model
  @Environment(Show.self) private var show
  let entry: History.Entry
  var body: some View {
    let e = entry, hot = "entry:" + e.id
    VStack(spacing: 0) {
      HStack(spacing: 8) {
        Button { model.show(.entry(e.id)) } label: {
          HStack(spacing: 8) {
            Text(e.title).font(.system(size: 14, weight: .semibold)).lineLimit(1)
            Text(e.undone ? "Put back" : e.date.formatted(.relative(presentation: .named))).font(.system(size: 12.5)).foregroundStyle(Ink.soft.color).lineLimit(1)
            Spacer(minLength: 4)
            if e.bytes > 0 { Text(size(e.bytes)).font(.mono(12.5)) }
          }.padding(.leading, 6).frame(height: 44).contentShape(.rect)
        }.buttonStyle(Plain())
        if e.canUndo { Button(e.moved.isEmpty ? "Undo" : "Put back") { model.undo(e); Sound.blip(300, 0.12, 700) }.buttonStyle(Put()).padding(.trailing, 4) }
      }
      .background(show.hot == hot || model.info == .entry(e.id) ? Ink.paper.color : .clear)
      Dashes()
    }.onHover { show.hot = $0 ? hot : show.hot == hot ? nil : show.hot }
  }
}

struct MenuBarRow: View {
  @AppStorage("menuBar") private var menuBar = false
  var body: some View {
    VStack(spacing: 0) {
      HStack {
        VStack(alignment: .leading, spacing: 1) { Text("Show Endod in the menu bar").font(.system(size: 14, weight: .semibold)); Text("Free space and what's chosen, while Endod is open.").font(.system(size: 12)).foregroundStyle(Ink.soft.color) }
        Spacer()
        Toggle("Show Endod in the menu bar", isOn: $menuBar).toggleStyle(Sw()).labelsHidden().padding(.trailing, 4)
      }.padding(.leading, 6).frame(minHeight: 48)
      Dashes()
    }
  }
}

// MARK: - The disk map

struct MapBody: View {
  @Environment(Model.self) private var model
  @Environment(Show.self) private var show
  var body: some View {
    let (dirs, items) = model.map()
    let parts = model.mapPath == home ? [] : model.mapPath.dropFirst(home.count + 1).split(separator: "/").map(String.init)
    VStack(alignment: .leading, spacing: 0) {
      if !parts.isEmpty {
        Button { up() } label: { (Text("← ") + Text((["Home"] + parts.dropLast()).joined(separator: " / ")) + Text("  esc").font(.mono(10.5))).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Ink.soft.color).lineLimit(1).truncationMode(.head) }
          .buttonStyle(Plain()).frame(height: 28).padding(.bottom, 8)
      }
      Lead(text: parts.isEmpty ? "Everything in your home folder as patches. A bigger patch takes more space. Click one to go inside." : "\(size(dirs.reduce(0) { $0 + $1.bytes } + items.reduce(0) { $0 + $1.bytes })) in \(plural(dirs.count + items.count, "place")). Click a patch to choose it, or to go inside.").padding(.bottom, 14).enter(.map, 3)
      if model.findings == nil { NeedsScan() } else {
        let all = (dirs.map { (id: "dir:" + $0.path, name: $0.name, bytes: $0.bytes, dir: Optional($0), item: Item?.none) } + items.map { (id: $0.id, name: $0.name, bytes: $0.bytes, dir: Dir?.none, item: Optional($0)) }).sorted { $0.bytes > $1.bytes }
        Rows {
          ForEach(Array(all.enumerated()), id: \.element.id) { n, e in
            if let item = e.item { ItemRow(item: item).enter(.map, n + 4) } else if let dir = e.dir {
              VStack(spacing: 0) {
                Button { act(model, Spec(id: e.id, name: e.name, act: .dir(dir.path)), box: Play.shared.lastList.first { $0.id == e.id }?.box) } label: {
                  HStack(spacing: 8) { Image(systemName: "folder.fill").foregroundStyle(Ink.cobalt.color).frame(width: 34); Text(e.name).font(.system(size: 14, weight: .semibold)).lineLimit(1).truncationMode(.middle); Spacer(); Text(size(e.bytes)).font(.mono(12.5)); Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold)).foregroundStyle(Ink.soft.color).padding(.trailing, 6) }
                    .frame(height: 42).background(show.hot == e.id ? Ink.paper.color : .clear).contentShape(.rect)
                }.buttonStyle(Plain())
                Dashes()
              }.onHover { show.hot = $0 ? e.id : show.hot == e.id ? nil : show.hot }.enter(.map, n + 4)
            }
          }
        }
        HStack(spacing: 10) {
          Foot()
          if !parts.isEmpty, case let total = dirs.reduce(0, { $0 + $1.bytes }) + items.reduce(0, { $0 + $1.bytes }), case let item = Engine.mapItem(model.mapPath, total), item.locked == nil, total > 0, model.picked.isEmpty {
            Button("Trash this folder") { model.review([item]) }.buttonStyle(Chunky(alt: true, small: true, size: 18))
          }
        }
      }
    }
  }
  private func up() {
    let from = model.mapPath
    Sound.blip(900, 0.12, 300, 0.025, square: false)
    withAnimation(.smoothly) { model.mapPath = from.folder.count < home.count ? home : from.folder; model.info = nil }
  }
}

// MARK: - The main button

/// Clean, Trash or Uninstall what is chosen, or Preview it while dry run is on.
struct Foot: View {
  @Environment(Model.self) private var model
  var list: [Item]?
  var body: some View {
    let l = list ?? model.picked, p = model.page
    let verb = model.dry ? "Preview" : l.contains(where: \.removesApp) ? "Uninstall" : p == .map || p == .files || p == .startup ? "Trash" : "Clean"
    let what = l.contains(where: \.removesApp) ? plural(l.count, "app") : size(model.bytes(l))
    HStack(spacing: 10) {
      Button(l.isEmpty ? "Choose something" : "▶ \(verb) \(what)") { model.review(l) }.buttonStyle(Chunky(size: "▶ \(verb) \(what)".count > 15 ? 22 : nil)).disabled(l.isEmpty)
        .keyboardShortcut(.return, modifiers: [])
      if l.count > 1 && list == nil { Button("Clear") { model.selected.subtract(l.map(\.id)); model.summarize(); Sound.blip(220, 0.1, 120) }.buttonStyle(Chunky(alt: true)) }
    }
  }
}

struct AIFoot: View {
  @Environment(Model.self) private var model
  var body: some View {
    Group {
      if model.busy == "models" { HStack(spacing: 10) { ProgressView().controlSize(.small); Lead(text: "Deleting the models.") } }
      else if model.aiOff.count == Intelligence.features.count && !model.unusedModels.isEmpty { Button("▶ Delete models") { model.deleteModels() }.buttonStyle(Chunky()) }
      else if model.profileWaiting { Button("▶ Approve changes") { model.offerProfile(thenDelete: true) }.buttonStyle(Chunky()) }
      else if model.aiOff.count < Intelligence.features.count { Button("▶ Turn all off") { model.turnOffAI() }.buttonStyle(Chunky()) }
      else { Lead(text: "Everything is off, and no model is left to delete.") }
    }
  }
}

/// The cleaning, in the panel: one cell for each thing, and the one being done now.
struct Working: View {
  @Environment(Model.self) private var model
  let job: Model.Job
  var body: some View {
    let now = job.lines.count, cells = min(24, max(1, job.items.count))
    VStack(alignment: .leading, spacing: 10) {
      Text(job.dry ? "CHECKING" : job.items.contains(where: \.removesApp) ? "UNINSTALLING" : "CLEANING").font(.disp(46))
      Text("\(size(job.finished + job.live)) of \(size(job.total))").font(.disp(34)).foregroundStyle(Ink.soft.color).contentTransition(.numericText())
      TimelineView(.periodic(from: .now, by: 0.5)) { t in
        let blink = Int(t.date.timeIntervalSinceReferenceDate * 2) % 2 == 0
        HStack(spacing: 3) {
          ForEach(0..<cells, id: \.self) { k in
            let at = Int(Double(now) / Double(max(1, job.items.count)) * Double(cells))
            (k < at ? Ink.forest : k == at && blink ? Ink.go : Ink.paper2).color.frame(height: 14).overlay { Rectangle().strokeBorder(Ink.ink.color, lineWidth: 2) }
          }
        }
      }
      HStack {
        Text(now < job.items.count ? job.items[now].name : "Done").font(.system(size: 14, weight: .bold)).lineLimit(1)
        Text("\(min(now + 1, job.items.count)) of \(job.items.count)").foregroundStyle(Ink.soft.color).monospacedDigit()
        Spacer()
        Button(job.stopping ? "Stopping" : "Stop after this") { model.stopAfterThis() }.buttonStyle(Plain()).font(.system(size: 13.5, weight: .bold)).disabled(job.stopping)
      }.frame(height: 34)
      Text(job.step).font(.system(size: 12)).foregroundStyle(Ink.soft.color).lineLimit(1).truncationMode(.middle)
    }
  }
}

// MARK: - Details

struct Detail: View {
  @Environment(Model.self) private var model
  let info: Model.Info
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Button { withAnimation(.smoothly) { model.info = nil } } label: { (Text("← \(model.page == .map ? (model.mapPath == home ? "Disk map" : model.mapPath.fileName) : model.page.short)  ") + Text("esc").font(.mono(10.5))).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Ink.soft.color) }
        .buttonStyle(Plain()).frame(height: 28).padding(.bottom, 8)
      ScrollView { VStack(alignment: .leading, spacing: 12) { content }.frame(maxWidth: .infinity, alignment: .leading) }.scrollIndicators(.automatic)
    }
    .transition(.move(edge: .trailing).combined(with: .opacity))
  }

  private func head(_ title: String, _ big: String? = nil, _ text: String = "") -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(title.uppercased()).font(.disp(title.count > 22 ? 34 : 46)).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
      if let big { Text(big.uppercased()).font(.disp(34)).foregroundStyle(Ink.soft.color) }
      if !text.isEmpty { Text(text).foregroundStyle(Ink.soft.color).fixedSize(horizontal: false, vertical: true).textSelection(.enabled).padding(.top, 4) }
    }
  }
  private func part<V: View>(_ title: String, @ViewBuilder _ body: () -> V) -> some View {
    VStack(alignment: .leading, spacing: 6) { Text.label(title, 10).foregroundStyle(Ink.soft.color); body() }
  }
  private func words(_ text: String) -> some View { Text(text).foregroundStyle(Ink.soft.color).fixedSize(horizontal: false, vertical: true) }

  @ViewBuilder private var content: some View {
    switch info {
    case .item(let id): if let i = model.item(id) { if i.pieces.isEmpty { item(i) } else { app(i) } } else { words("This is gone.") }
    case .ai(let id): if let f = Intelligence.features.first(where: { $0.id == id }) { ai(f) }
    case .tweak(let id): if let t = Tweaks.find(id) { tweak(t) }
    case .startup(let id): if let g = model.groups.first(where: { $0.id == id }) { startup(g) }
    case .check(let id): if let c = model.checks.first(where: { $0.id == id }) { check(c) }
    case .autopilot(let job): autopilot(job)
    case .entry(let id): if let e = model.entries.first(where: { $0.id == id }) { entry(e) }
    case .selection: EmptyView()
    }
  }

  @ViewBuilder private func item(_ i: Item) -> some View {
    head(i.name, i.tag == "Size unknown" ? "Size unknown" : size(i.bytes), i.locked != nil ? i.lockReason : i.effect)
    if i.locked == nil {
      Facts(rows: [("Goes to", i.method == .trash ? "Trash" : "Deleted for good"), ("Undo", i.method == .trash ? "Until you empty the Trash" : i.method == .emptyTrash || i.method == .snapshots ? "No" : "Not needed, it rebuilds"),
                   i.section == .projects ? ("Last change", i.tag) : nil, i.needsPassword ? ("Password", "Asks once") : nil, i.manager.map { ("Package manager", $0.rawValue) }, i.paths.count == 1 ? ("Where", i.paths[0].tilde) : nil].compactMap { $0 })
    }
    if !i.parts.isEmpty { part(i.group == "copies" ? "Copies" : "What's inside") { Bars(parts: i.parts) } }
    if i.locked == nil {
      if let m = i.manager, let project = i.project { part("To get it back") { Pre(lines: ["cd \(project.tilde)", m.install]) } }
      else if i.method != .trash { part("Endod runs") { Pre(lines: i.command) } }
    }
    HStack(spacing: 10) {
      if i.selectable { Button(model.selected.contains(i.id) ? "Keep it" : "Choose it") { act(model, Scenes.spec(model, i)) }.buttonStyle(Chunky(alt: model.selected.contains(i.id), small: true)) }
      if i.locked == "Needs access" { Button("Settings") { model.open("com.apple.settings.PrivacySecurity.extension?Privacy_AllFiles") }.buttonStyle(Chunky(small: true)) }
      if let p = i.paths.first { Button("Finder") { model.reveal(p) }.buttonStyle(Chunky(alt: true, small: true)) }
    }.padding(.top, 6)
  }

  @ViewBuilder private func app(_ i: Item) -> some View {
    let now = model.chosen(i), picked = Set(now.paths), left = i.group == "left"
    head(i.name, size(now.bytes), left ? "The app is gone, but these stayed." : i.tag == "Open now" ? "Endod asks it to quit first, so save your work." : "Last used: \(i.tag.lowercased()). Documents you made with it stay.")
    if i.locked != nil { words(i.lockReason) } else {
      HStack(spacing: 10) {
        Button(left ? "Trash" : "Uninstall") { model.review([now]) }.buttonStyle(Chunky(small: true)).disabled(picked.isEmpty || !left && !now.removesApp)
        if !left, i.pieces.contains(where: { $0.sure && $0.kind != .app && $0.kind != .background }) {
          Button("Reset") { model.review([i.choosing(Set(i.pieces.filter { $0.sure && $0.kind != .app && $0.kind != .background }.map(\.path)))]) }.buttonStyle(Chunky(alt: true, small: true)).help("Removes its settings and data, and keeps the app.")
        }
        Button("Finder") { model.reveal(i.pieces[0].path) }.buttonStyle(Chunky(alt: true, small: true))
      }
      ForEach(Piece.Kind.allCases, id: \.self) { kind in
        let list = i.pieces.filter { $0.kind == kind && $0.sure }
        if !list.isEmpty { part(kind.rawValue) { pieces(list, i, picked) } }
      }
      let maybe = i.pieces.filter { !$0.sure }
      if !maybe.isEmpty { part("Might belong to this app") { words("The name is similar. These can hold your own work, so look inside before you choose them."); pieces(maybe, i, picked) } }
      if !i.notes.isEmpty { part("Good to know") { ForEach(i.notes, id: \.self) { words($0) } } }
    }
  }
  private func pieces(_ list: [Piece], _ i: Item, _ picked: Set<String>) -> some View {
    VStack(spacing: 0) {
      ForEach(list) { p in
        Button {
          var next = picked
          if !next.insert(p.path).inserted { next.remove(p.path) }
          Sound.blip(next.contains(p.path) ? 660 : 330, 0.04)
          withAnimation(.smoothly) { model.choices[i.id] = next }
        } label: {
          HStack(spacing: 11) {
            Box(on: picked.contains(p.path), side: 18)
            VStack(alignment: .leading, spacing: 1) { Text(p.path.fileName).lineLimit(1).truncationMode(.middle); Text(p.path.folder.tilde).font(.system(size: 10.5)).foregroundStyle(Ink.soft.color).lineLimit(1).truncationMode(.middle) }.frame(maxWidth: .infinity, alignment: .leading)
            Text(size(p.bytes)).font(.mono(12))
          }.font(.system(size: 12.5, weight: .medium)).frame(minHeight: 36).contentShape(.rect)
        }.buttonStyle(Plain()).help(p.path.tilde).contextMenu { Button("Show in Finder") { model.reveal(p.path) } }
        Dashes()
      }
    }
  }

  @ViewBuilder private func ai(_ f: Intelligence.Feature) -> some View {
    let want = !model.aiDraft.contains(f.id)
    head(f.name, nil, f.detail)
    Facts(rows: [("Now", model.aiOff.contains(f.id) ? "Off" : "On"), ("Needs", f.needs), ("Undo", "Any time")])
    part("Settings Endod changes") { if f.keys.isEmpty { words("This one has no setting. Endod blocks its model from downloading and deletes it.") } else { Pre(lines: f.keys) } }
    if !f.models.isEmpty { part("Models it uses") { words(Intelligence.models.filter { f.models.contains($0.id) }.map(\.name).joined(separator: ", ") + ". A model can go once every feature that uses it is off.") } }
    Button(want ? "Turn off" : "Turn on") { if want { model.aiDraft.insert(f.id) } else { model.aiDraft.remove(f.id) }; Sound.blip(want ? 400 : 520, 0.07) }.buttonStyle(Chunky(alt: !want, small: true))
    words("Switches take effect when you approve the profile.")
  }

  @ViewBuilder private func tweak(_ t: Tweak) -> some View {
    let on = model.isOn(t)
    head(t.name, nil, t.detail)
    if !t.note.isEmpty { words(t.note) }
    Facts(rows: [("Now", model.tweaksOn.contains(t.id) ? "On" : "Off"), ("Restarts", t.restart ?? "Nothing"), ("You approve", t.usesProfile ? "A profile in System Settings" : "Nothing"), ("Undo", t.usesProfile ? "Any time" : "Puts your old value back")])
    part("What changes") { Pre(lines: t.changes.map(\.words)) }
    Button(on ? "Turn off" : "Turn on") { model.set(t, !on) }.buttonStyle(Chunky(alt: on, small: true))
  }

  @ViewBuilder private func startup(_ g: Startup.Group) -> some View {
    head(g.name, nil, g.effect)
    Facts(rows: [("Now", g.enabled ? "On" : "Off"), ("Password", g.needsPassword ? "Needed" : "Not needed"), ("Undo", "Turn it back on")])
    part("Files and when they start") { Facts(rows: g.jobs.map { ($0.file.fileName, $0.when + ($0.enabled ? "" : ", off")) }) }
    HStack(spacing: 10) {
      Button(g.enabled ? "Turn off" : "Turn on") { model.set(g, !g.enabled) }.buttonStyle(Chunky(alt: g.enabled, small: true)).disabled(model.busy != nil)
      if let file = g.jobs.first?.file { Button("Finder") { model.reveal(file) }.buttonStyle(Chunky(alt: true, small: true)) }
    }
  }

  @ViewBuilder private func check(_ c: Guard.Check) -> some View {
    head(c.name, c.label, c.what)
    if !c.keys.isEmpty { part("Files in ~/.ssh") { Facts(rows: c.keys.map { ($0.0, $0.1) }) } }
    else if !c.answer.isEmpty { part("What macOS answered") { Pre(lines: [c.answer], prompt: false) } }
    part("How Endod checks") { Pre(lines: [c.command]) }
    part(c.good == false ? "To fix it" : "Where to change it") { words(c.fix) }
    HStack(spacing: 10) {
      if c.id == "firewall" && c.good == false { Button("Turn on") { model.firewall(); Sound.tune() }.buttonStyle(Chunky(small: true)) }
      if c.id == "touchid" { Button(c.good == true ? "Turn off" : "Turn on") { model.touchForSudo(c.good != true); Sound.tune() }.buttonStyle(Chunky(alt: c.good == true, small: true)) }
      if c.id != "ssh" && c.id != "sip" && c.id != "touchid" { Button("Settings") { model.open(c.id == "firewall" ? "com.apple.Network-Settings.extension?Firewall" : c.id == "xprotect" ? "com.apple.Software-Update-Settings.extension" : "com.apple.settings.PrivacySecurity.extension") }.buttonStyle(Chunky(alt: true, small: true)) }
    }
  }

  @ViewBuilder private func autopilot(_ job: Autopilot.Job) -> some View {
    @Bindable var model = model
    let on = model.jobsOn.contains(job)
    head(job.name, nil, job.detail)
    if job == .sweep {
      part("When") {
        Picker("Day", selection: $model.settings.sweepDay) { ForEach(1...7, id: \.self) { Text(Calendar.current.weekdaySymbols[$0 - 1]).tag($0) } }
        Picker("Time", selection: $model.settings.sweepHour) { ForEach(0..<24, id: \.self) { Text("\($0):00").tag($0) } }
      }
      let list = model.items(.caches).filter { model.settings.chosen.contains($0.id) }
      part("What it cleans") {
        if !list.isEmpty { Bars(parts: list.sorted { $0.bytes > $1.bytes }.prefix(8).map { Part($0.name, $0.bytes) }) }
        words(model.settings.chosen.isEmpty ? "Nothing yet. Choose caches on the Caches page first." : "\(plural(model.settings.chosen.count, "cache")) you chose on the Caches page. It never empties the Trash.")
      }
    }
    if job == .low { part("Warn below") { Picker("Free space", selection: $model.settings.lowLimit) { ForEach([10, 20, 50, 100], id: \.self) { Text("\($0) GB").tag($0) } } } }
    Facts(rows: [("Now", on ? "On" : "Off"), ("Runs as", "You, without administrator rights"), ("Internet", "Not used")])
    Button(on ? "Turn off" : "Turn on") { model.set(job, !on) }.buttonStyle(Chunky(alt: on, small: true))
      .onChange(of: model.settings) { old, new in if on && (old.sweepDay != new.sweepDay || old.sweepHour != new.sweepHour) { model.set(job, true) } }
  }

  @ViewBuilder private func entry(_ e: History.Entry) -> some View {
    head(e.title, e.bytes > 0 ? size(e.bytes) : nil, e.detail)
    Facts(rows: [("When", e.date.formatted(date: .abbreviated, time: .shortened)), ("Undo", e.undone ? "Already put back" : e.canUndo ? "Available" : "Not needed")])
    if !e.moved.isEmpty { part("Where it was") { Pre(lines: e.moved.map(\.from.tilde), prompt: false) } }
    else if !e.commands.isEmpty { part("What ran") { Pre(lines: e.commands) } }
    if e.canUndo { Button(e.moved.isEmpty ? "Undo" : "Put back") { model.undo(e); Sound.blip(300, 0.12, 700) }.buttonStyle(Chunky(small: true)) }
  }
}

/// Facts in two columns between dashed lines.
struct Facts: View {
  let rows: [(String, String)]
  var body: some View {
    VStack(spacing: 0) {
      Dashes()
      ForEach(Array(rows.enumerated()), id: \.offset) { _, r in
        HStack(alignment: .top) { Text(r.0).foregroundStyle(Ink.soft.color); Spacer(minLength: 10); Text(r.1).fontWeight(.semibold).multilineTextAlignment(.trailing) }
          .font(.system(size: 13)).padding(.vertical, 8).padding(.horizontal, 2).textSelection(.enabled)
        Dashes()
      }
    }
  }
}

/// A command, the way you'd type it in Terminal.
struct Pre: View {
  let lines: [String]
  var prompt = true
  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      ForEach(Array(lines.enumerated()), id: \.offset) { _, l in
        (Text(prompt ? "~ % " : "").foregroundColor(Ink.go.color) + Text(l)).font(.mono(12.5)).fixedSize(horizontal: false, vertical: true)
      }
    }
    .textSelection(.enabled).foregroundStyle(Ink.paper.color).padding(.horizontal, 13).padding(.vertical, 10).frame(maxWidth: .infinity, alignment: .leading).background(Ink.ink.color)
  }
}

struct Bars: View {
  let parts: [Part]
  @State private var grown = false
  var body: some View {
    let most = Double(max(1, parts.map(\.bytes).max() ?? 1))
    VStack(spacing: 8) {
      ForEach(Array(parts.enumerated()), id: \.offset) { _, p in
        VStack(spacing: 3) {
          HStack { Text(p.name).lineLimit(1).truncationMode(.middle); Spacer(minLength: 8); Text(size(p.bytes)).font(.mono(12)) }.font(.system(size: 12.5))
          GeometryReader { g in Ink.paper2.color.overlay(alignment: .leading) { Ink.ink.color.frame(width: grown ? max(3, g.size.width * Double(p.bytes) / most) : 0) } }.frame(height: 6)
        }
      }
    }.onAppear { withAnimation(.spring(response: 0.7, dampingFraction: 0.85)) { grown = true } }
  }
}
