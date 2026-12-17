import EndodCore
import SwiftUI

@main struct EndodApp: App {
  @State private var model = Model()
  @AppStorage("menuBar") private var menuBar = false
  @NSApplicationDelegateAdaptor private var delegate: Delegate

  init() { _ = PoolView.Renderer.pipeline }

  var body: some Scene {
    Window("Endod", id: "main") { Root().environment(model) }
      .windowStyle(.hiddenTitleBar).windowResizability(.contentSize)
      .commands {
        CommandGroup(replacing: .newItem) {}
        CommandGroup(after: .appInfo) { Button("Install the endod Command…") { installCommand() } }
        CommandMenu("Go") {
          ForEach(Array(Page.allCases.prefix(9).enumerated()), id: \.offset) { i, page in
            Button(page.name) { model.go(page) }.keyboardShortcut(KeyEquivalent(Character("\(i + 1)")))
          }
          ForEach(Page.allCases.suffix(3)) { page in Button(page.name) { model.go(page) } }
          Divider()
          Button("Search") { model.searching = true }.keyboardShortcut("k")
          Button("Scan") { model.go(.overview); model.scan() }.keyboardShortcut("r")
          Button("Review Selection") { model.review() }.keyboardShortcut(.return)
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

struct Root: View {
  static let size = CGSize(width: 1200, height: 760)
  @Environment(Model.self) private var model
  @Environment(\.colorScheme) private var scheme
  @Environment(\.accessibilityReduceMotion) private var still
  @AppStorage("look") private var look = "light"
  @AppStorage("macPointer") private var macPointer = false
  @State private var visible = true
  @State private var front = true
  @Namespace private var space

  var body: some View {
    let theme = Theme(hue: model.page.hue, dark: look == "dark" || look == "auto" && scheme == .dark)
    HStack(spacing: 0) {
      Sidebar()
      VStack(spacing: 0) {
        toolbar(theme)
        HStack(spacing: 0) {
          PageView(space: space).frame(maxWidth: .infinity, maxHeight: .infinity)
          if model.info != nil { Panel().frame(width: 336).transition(.move(edge: .trailing).combined(with: .opacity)) }
        }.clipped()
        Dock()
      }
    }
    .overlay { if model.sheet != nil { SheetView() } }
    .overlay { if model.searching { Search() } }
    .overlay(alignment: .bottom) { toast(theme) }
    .font(.system(size: 13)).foregroundStyle(theme.ink).pointer(.arrow)
    // One fixed size, so every column has a known width and nothing can collide.
    .frame(width: Root.size.width, height: Root.size.height).background(theme.window).ignoresSafeArea()
    .frame(width: Root.size.width, height: Root.size.height - 28)
    .environment(\.theme, theme).environment(\.moving, visible && front && !still)
    .preferredColorScheme(look == "auto" ? nil : look == "dark" ? .dark : .light)
    .animation(.easeInOut(duration: 0.4), value: model.page.hue)
    #if SHOTS
    .task { Shots.run(model) }
    #endif
    .onReceive(NotificationCenter.default.publisher(for: NSWindow.didChangeOcclusionStateNotification)) { note in
      if let w = note.object as? NSWindow, w.identifier?.rawValue.contains("main") == true { visible = w.occlusionState.contains(.visible) }
    }
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in front = true; model.refresh() }
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in front = model.phase == .scanning || model.sheet == .cleaning }
    .onChange(of: model.sheet) { old, _ in if old == .cleaning { front = NSApp.isActive } }
    .onChange(of: model.phase) { _, new in
      if new == .done { Task { try? await Task.sleep(for: .seconds(4)); front = NSApp.isActive } }
    }
    .onExitCommand { withAnimation(.smoothly) { if model.searching { model.searching = false } else if case .cleaning = model.sheet {} else if model.sheet != nil { model.sheet = nil } else { model.info = nil } } }
  }

  private func toolbar(_ theme: Theme) -> some View {
    HStack(spacing: 8) {
      (Text("endod / ").foregroundStyle(theme.dim) + Text(model.page.command).fontWeight(.semibold)).font(.system(size: 12))
      if model.live {
        HStack(spacing: 5) { Circle().fill(oklch(0.68, 0.17, 150)).frame(width: 7, height: 7); Text("Live") }.font(.system(size: 11, weight: .medium)).foregroundStyle(theme.dim)
          .padding(.leading, 6).help("Changes you make in Finder or Terminal show up here by themselves.").transition(.opacity)
      }
      Spacer()
      Button { model.searching = true } label: {
        HStack { Text("Search"); Spacer(); Text("⌘K").font(.system(size: 11)).opacity(0.75) }.foregroundStyle(theme.dim).padding(.horizontal, 12).frame(width: 200, height: 32).background(theme.card, in: .rect(cornerRadius: 11, style: .continuous)).shadow(color: theme.shadow, radius: 5, y: 2)
      }.buttonStyle(Plain())
      Menu { Picker("Look", selection: $look) { Text("Light").tag("light"); Text("Dark").tag("dark"); Text("Same as macOS").tag("auto") }.pickerStyle(.inline); Toggle("Use the macOS pointer", isOn: $macPointer) } label: { Image(systemName: "circle.lefthalf.filled") }
        .menuStyle(.button).buttonStyle(Round()).menuIndicator(.hidden).accessibilityLabel("Look")
    }.padding(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 18)).frame(height: 56).background(WindowDragGesture2())
  }

  @ViewBuilder private func toast(_ theme: Theme) -> some View {
    if let t = model.toast {
      HStack(spacing: 14) {
        Text(t.text).fixedSize(horizontal: false, vertical: true)
        if let b = t.button { Button(b) { t.action?() }.buttonStyle(Plain()).fontWeight(.semibold).foregroundStyle(Theme.gold) }
      }.font(.system(size: 13)).foregroundStyle(.white).padding(.horizontal, 18).padding(.vertical, 12).frame(maxWidth: 560)
        .background(oklch(0.2, 0.02, theme.hue), in: .rect(cornerRadius: 16, style: .continuous)).shadow(color: .black.opacity(0.3), radius: 16, y: 8)
        .padding(.bottom, 84).transition(.move(edge: .bottom).combined(with: .opacity))
    }
  }
}

/// Lets the empty part of the toolbar move the window.
struct WindowDragGesture2: View { var body: some View { Color.clear.contentShape(.rect).gesture(WindowDragGesture()) } }

struct Sidebar: View {
  @Environment(Model.self) private var model
  @Environment(\.theme) private var theme
  @Namespace private var space
  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      HStack(spacing: 9) {
        Berry().frame(width: 34, height: 34)
        VStack(alignment: .leading, spacing: 0) { Text("endod").font(.system(size: 20, weight: .bold)).tracking(-0.4); Text("እንዶድ").font(.system(size: 11, weight: .medium)).foregroundStyle(theme.dim) }
      }.padding(EdgeInsets(top: 46, leading: 8, bottom: 10, trailing: 0))
      ForEach(Page.groups, id: \.1) { title, pages in
        if let title { Text(title).font(.system(size: 11, weight: .semibold)).foregroundStyle(theme.dim).padding(EdgeInsets(top: 11, leading: 12, bottom: 4, trailing: 0)) }
        ForEach(pages) { row($0) }
      }
      Spacer(minLength: 8)
      gauge
    }
    .padding(EdgeInsets(top: 0, leading: 14, bottom: 14, trailing: 10)).frame(width: 222).background(WindowDragGesture2())
  }
  private func row(_ page: Page) -> some View {
    let on = model.page == page
    return Button { model.go(page) } label: {
      HStack(spacing: 10) {
        Image(systemName: page.symbol).font(.system(size: 13, weight: .medium)).foregroundStyle(on ? theme.accent : theme.ink).frame(width: 18)
        Text(page.name).fontWeight(on ? .semibold : .regular).lineLimit(1)
        Spacer(minLength: 2)
        Text(page.command).font(.system(size: 11)).foregroundStyle(theme.dim)
      }
      .padding(.horizontal, 11).frame(height: 32)
      .background { if on { RoundedRectangle(cornerRadius: 11, style: .continuous).fill(theme.card).shadow(color: theme.shadow, radius: 6, y: 3).matchedGeometryEffect(id: "nav", in: space) } }
      .contentShape(.rect)
    }.buttonStyle(Plain()).accessibilityAddTraits(on ? .isSelected : [])
  }
  private var gauge: some View {
    let used = Double(model.total - model.free) / Double(model.total)
    let ready = Double(model.bytes(model.items(.caches).filter { model.selected.contains($0.id) && $0.selectable })) / Double(model.total)
    return VStack(alignment: .leading, spacing: 8) {
      HStack { Text("\(size(model.free)) free").fontWeight(.semibold).contentTransition(.numericText()); Spacer(); Text("of \(size(model.total))") }.font(.system(size: 12))
      GeometryReader { g in
        HStack(spacing: 2) {
          theme.ink.opacity(0.85).frame(width: g.size.width * max(0, used - ready))
          LinearGradient(colors: [Theme.amber, Theme.gold], startPoint: .leading, endPoint: .trailing).frame(width: g.size.width * ready)
          Spacer(minLength: 0)
        }.background(theme.well).clipShape(.capsule)
      }.frame(height: 9)
      Text(model.dry ? "Dry run is on. Nothing gets removed." : "Real cleaning is on.").font(.system(size: 11)).foregroundStyle(theme.dim)
    }.padding(13).card(17)
  }
}

/// The bar at the bottom: the same action as a command, and the main button.
struct Dock: View {
  @Environment(Model.self) private var model
  @Environment(\.theme) private var theme
  var body: some View {
    @Bindable var model = model
    HStack(spacing: 14) {
      Text("›").font(.system(size: 17, weight: .bold)).foregroundStyle(Theme.amber)
      Text(command).font(.system(size: 13)).lineLimit(1).truncationMode(.tail).textSelection(.enabled).pointer(.text)
      Spacer(minLength: 8)
      Button { model.copy(command) } label: { Image(systemName: "square.on.square") }.buttonStyle(Round()).accessibilityLabel("Copy command")
      Toggle(isOn: $model.dry) { Text("Dry run") }.toggleStyle(CheckStyle())
      action
    }
    .padding(EdgeInsets(top: 0, leading: 18, bottom: 0, trailing: 10)).frame(height: 52).card(19).padding(EdgeInsets(top: 0, leading: 10, bottom: 16, trailing: 18))
  }

  private var command: String {
    let p = model.page, picked = model.picked, run = model.dry ? "" : " --run"
    func quote(_ s: String) -> String { s.rangeOfCharacter(from: .init(charactersIn: " ()'&")) == nil ? s : "\"\(s)\"" }
    switch p {
    case .overview where model.phase != .done: return "endod scan"
    case .overview, .caches: return picked.isEmpty ? "endod gc" : "endod gc " + picked.map { quote($0.id) }.joined(separator: " ") + run
    case .projects, .files, .apps: return picked.isEmpty ? "endod \(p.command)" : "endod \(p.command) rm " + picked.map { quote(($0.project ?? $0.paths[0]).tilde) }.joined(separator: " ") + run
    case .map: return "endod map " + quote(model.mapPath.tilde)
    case .startup: return model.startupTab == "left" ? "endod daemons prune" + run : "endod daemons"
    case .ai: return model.aiDraft.isEmpty ? "endod ai" : "endod ai off \(model.aiDraft.count == Intelligence.features.count ? "--all" : model.aiDraft.sorted().joined(separator: " "))" + run
    default: return "endod \(p.command)"
    }
  }

  @ViewBuilder private var action: some View {
    switch model.page {
    case .ai:
      if model.aiOff.count == Intelligence.features.count { Button("Delete models") { model.deleteModels() }.buttonStyle(Pill(main: true)).disabled(model.busy != nil) }
      else if model.profileWaiting { Button("Approve changes") { model.offerProfile(thenDelete: true) }.buttonStyle(Pill(main: true)) }
      else { Button("Turn all off and delete models") { model.turnOffAI() }.buttonStyle(Pill(main: true)) }
    case .tweaks: if model.profileWaiting { Button("Approve changes") { model.offerProfile() }.buttonStyle(Pill(main: true)) }
    case .guardian: Button("Check again") { model.refresh() }.buttonStyle(Pill())
    case .caches, .projects, .files, .map, .apps: review
    case .startup: if model.startupTab == "left" { review }
    default: EmptyView()
    }
  }
  private var review: some View {
    let picked = model.picked
    let word = model.page == .apps && (picked.isEmpty ? model.appTab == "installed" : picked.contains(where: \.removesApp)) ? "Uninstall" : "Review"
    return Button(picked.isEmpty ? word : "\(word) \(size(model.bytes(picked)))") { model.review() }.buttonStyle(Pill(main: true)).disabled(picked.isEmpty)
  }
}
struct CheckStyle: ToggleStyle {
  func makeBody(configuration: Configuration) -> some View {
    Button { configuration.isOn.toggle() } label: { HStack(spacing: 7) { Check(on: configuration.isOn); configuration.label } }.buttonStyle(Plain()).accessibilityAddTraits(.isToggle).accessibilityValue(configuration.isOn ? "On" : "Off")
  }
}

/// Review, cleaning, and the receipt.
struct SheetView: View {
  @Environment(Model.self) private var model
  @Environment(\.theme) private var theme
  var body: some View {
    ZStack {
      Color.black.opacity(0.42).ignoresSafeArea().onTapGesture { if case .cleaning = model.sheet {} else { close() } }
      VStack(alignment: .leading, spacing: 14) { content }.padding(24).frame(width: 540).background { RoundedRectangle(cornerRadius: 26, style: .continuous).fill(theme.card).shadow(color: .black.opacity(0.35), radius: 40, y: 20) }
    }.transition(.opacity)
  }
  private func close() { withAnimation(.smoothly) { model.sheet = nil } }
  private func title(_ t: String, _ s: String) -> some View {
    VStack(alignment: .leading, spacing: 5) { Text(t).font(.system(size: 20, weight: .semibold)); Text(s).foregroundStyle(theme.dim).fixedSize(horizontal: false, vertical: true) }
  }
  private func list<D: RandomAccessCollection, V: View>(_ data: D, @ViewBuilder _ row: @escaping (D.Element) -> V) -> some View where D.Element: Identifiable {
    ScrollView { LazyVStack(spacing: 0) { ForEach(data) { d in row(d).padding(.vertical, 8); theme.line.frame(height: 1) } }.padding(.horizontal, 14) }
      .frame(height: min(340, CGFloat(data.count) * 50 + 4)).background(theme.well, in: .rect(cornerRadius: 15, style: .continuous))
  }

  @ViewBuilder private var content: some View {
    switch model.sheet {
    case .review(let items):
      let uninstall = items.contains(where: \.removesApp), open = items.filter { $0.removesApp && $0.tag == "Open now" }
      let total = size(model.bytes(items)), trash = items.filter { $0.method == .trash }, gone = items.count - trash.count
      title(uninstall ? (items.count == 1 ? "Uninstall \(items[0].name)?" : "Uninstall \(plural(items.filter(\.removesApp).count, "app"))?") : model.dry ? "Preview \(total)" : trash.isEmpty ? "Delete \(total)?" : gone == 0 ? "Move \(total) to the Trash?" : "Clean \(total)?",
        uninstall ? "\(total) and \(plural(items.reduce(0) { $0 + $1.paths.count }, "item")) go to the Trash. You can put them back from History until you empty it. Endod asks for your password first.\(open.isEmpty ? "" : " \(open.map(\.name).joined(separator: ", ")) will be asked to quit, so save your work.")"
        : model.dry ? "Dry run is on. The preview checks every item and changes nothing. You can also do it for real, just this once."
        : trash.isEmpty ? (items.contains { $0.caution } ? "Read the notes in red first. Deleted files can't be put back." : "These files are deleted right away. Apps and tools rebuild them when needed.")
        : gone == 0 ? "The space comes back when you empty the Trash. Until then, you can put everything back from History." : "\(plural(trash.count, "item")) go to the Trash. The rest is deleted right away.")
      list(items) { i in
        HStack {
          VStack(alignment: .leading, spacing: 1) { Text(i.name).fontWeight(.medium); Text(i.pieces.isEmpty ? i.command.first ?? "" : i.removesApp ? "App and \(plural(i.paths.count - 1, "related file"))" : plural(i.paths.count, "file")).font(.system(size: 11)).foregroundStyle(theme.dim).lineLimit(1).truncationMode(.middle).help(i.command.joined(separator: "\n")) }
          Spacer()
          if i.caution { Text(i.tag).font(.system(size: 12)).foregroundStyle(theme.warn) }
          Text(i.tag == "Size unknown" ? "?" : size(i.bytes)).fontWeight(.semibold).monospacedDigit()
        }
      }
      HStack { Spacer(); Button("Keep everything") { close() }.buttonStyle(Pill())
        if model.dry { Button("Run preview") { model.clean(items) }.buttonStyle(Pill()) }
        Button(uninstall ? "Uninstall" : trash.isEmpty ? "Delete" : gone == 0 ? "Move to Trash" : "Clean") { model.clean(items, real: true) }.buttonStyle(Pill(main: true)) }
    case .cleaning: if let job = model.job { Progress(job: job) }
    case .receipt(let r):
      let skipped = r.lines.filter { !$0.outcome.good }
      title(r.title, r.dry ? "This was a preview, so nothing changed. To clean for real, turn off Dry run at the bottom of the window."
        : [r.trashed > 0 ? "Empty the Trash to get that space back." : "", r.deleted > 0 ? "macOS now shows \(size(model.free)) free. It can take a moment to catch up." : "", skipped.isEmpty ? "" : "\(plural(skipped.count, "item")) stayed. The reasons are below."].filter { !$0.isEmpty }.joined(separator: " "))
      list(r.lines) { l in
        HStack {
          VStack(alignment: .leading, spacing: 1) { Text(l.name).fontWeight(.medium); Text(l.outcome.text).font(.system(size: 11)).foregroundStyle(l.outcome.good ? theme.dim : theme.warn).fixedSize(horizontal: false, vertical: true) }
          Spacer(); Text(size(l.bytes)).fontWeight(.semibold).monospacedDigit()
        }
      }
      HStack {
        Spacer()
        if r.dry { Button("Turn off dry run") { model.dry = false; close() }.buttonStyle(Pill()) } else { Button("Open History") { close(); model.go(.history) }.buttonStyle(Pill()) }
        Button("Done") { close() }.buttonStyle(Pill(main: true)).keyboardShortcut(.defaultAction)
      }
    case nil: EmptyView()
    }
  }
}

/// One bubble for each app. It pops when the app is gone.
struct AppBubbles: View {
  let job: Model.Job
  @State private var soap = Soap()
  @State private var icons: [String: NSImage] = [:]
  var body: some View {
    let apps = job.items.filter(\.removesApp), shown = Array(apps.prefix(9)), n = Double(shown.count)
    let gone = Set(job.lines.filter(\.outcome.good).map(\.id)), r = min(46.0, 236 / max(1, n))
    BubbleStage(soap: soap, specs: shown.enumerated().filter { !gone.contains($0.element.id) || job.dry }.map { i, a in
      Soap.Spec(id: a.id, x: 246 + (Double(i) - (n - 1) / 2) * r * 2.12, y: 62 + (i % 2 == 0 || n < 3 ? 0 : 6), r: r)
    }, key: "apps", images: icons).frame(width: 492, height: 124)
      .onAppear { for a in shown { if let p = a.paths.first { icons[a.id] = NSWorkspace.shared.icon(forFile: p) } } }
  }
}

/// What is being cleaned right now, what is done, and what is next.
struct Progress: View {
  @Environment(Model.self) private var model
  @Environment(\.theme) private var theme
  let job: Model.Job
  var body: some View {
    let now = job.lines.count, freed = job.finished + job.live
    VStack(alignment: .leading, spacing: 14) {
      HStack(alignment: .firstTextBaseline) {
        Text(job.dry ? "Checking" : job.items.contains(where: \.removesApp) ? "Uninstalling" : "Cleaning").font(.system(size: 20, weight: .semibold))
        Spacer()
        TimelineView(.periodic(from: job.start, by: 1)) { t in Text(clock(t.date.timeIntervalSince(job.start))).foregroundStyle(theme.dim).monospacedDigit() }
      }
      HStack(alignment: .firstTextBaseline, spacing: 6) {
        Text(size(freed)).font(.system(size: 34, weight: .bold)).tracking(-1).contentTransition(.numericText())
        Text("of \(size(job.total)) \(job.dry ? "checked" : job.items.allSatisfy { $0.method == .trash } ? "moved" : "cleaned")").foregroundStyle(theme.dim)
        Spacer()
        Text("\(Int(job.share * 100))%").font(.system(size: 17, weight: .semibold)).contentTransition(.numericText())
      }.monospacedDigit().animation(.smoothly, value: freed)
      if job.items.contains(where: \.removesApp) { AppBubbles(job: job) } else { Tank(left: 1 - job.share).frame(height: 76).background(theme.well).clipShape(.rect(cornerRadius: 16, style: .continuous)) }
      ScrollViewReader { reader in
        ScrollView {
          VStack(spacing: 0) { ForEach(Array(job.items.enumerated()), id: \.element.id) { i, item in row(i, item, now).id(i); if i < job.items.count - 1 { theme.line.frame(height: 1) } } }.padding(.horizontal, 14)
        }
        .frame(height: min(264, CGFloat(job.items.count) * 44)).background(theme.well, in: .rect(cornerRadius: 15, style: .continuous))
        .onChange(of: now) { _, n in withAnimation(.smoothly) { reader.scrollTo(min(n, job.items.count - 1), anchor: .center) } }
      }
      HStack {
        Text("\(now) of \(job.items.count) done").foregroundStyle(theme.dim).monospacedDigit()
        Spacer()
        Button(job.stopping ? "Stopping after this item" : "Stop after this item") { model.stopAfterThis() }.buttonStyle(Pill()).disabled(job.stopping)
      }
    }.accessibilityElement(children: .contain)
  }
  private func clock(_ s: TimeInterval) -> String { String(format: "%d:%02d", max(0, Int(s)) / 60, max(0, Int(s)) % 60) }
  private func row(_ i: Int, _ item: Item, _ now: Int) -> some View {
    let line = i < now ? job.lines[i] : nil
    return HStack(spacing: 11) {
      ZStack {
        if let line { Image(systemName: line.outcome.good ? "checkmark.circle.fill" : "minus.circle.fill").foregroundStyle(line.outcome.good ? theme.accent : theme.warn) }
        else if i == now { ProgressView().controlSize(.small) }
        else { Circle().strokeBorder(theme.ink.opacity(0.22), lineWidth: 1.5).frame(width: 14, height: 14) }
      }.frame(width: 18)
      VStack(alignment: .leading, spacing: 1) {
        Text(item.name).fontWeight(i == now ? .semibold : .medium).lineLimit(1).truncationMode(.middle)
        if i <= now { Text(line?.outcome.text ?? job.step).font(.system(size: 11)).foregroundStyle(line?.outcome.good == false ? theme.warn : theme.dim).lineLimit(1).truncationMode(.middle) }
      }
      Spacer(minLength: 8)
      if i == now && !job.dry {
        TimelineView(.periodic(from: job.itemStart, by: 1)) { t in Text("\(max(0, Int(t.date.timeIntervalSince(job.itemStart)))) s").font(.system(size: 11)).foregroundStyle(theme.dim).monospacedDigit() }
      }
      Text(size(line.map { $0.outcome.good ? $0.bytes : 0 } ?? item.bytes)).fontWeight(.semibold).monospacedDigit()
    }.frame(height: 43).opacity(i > now ? 0.6 : 1)
  }
}

struct Search: View {
  @Environment(Model.self) private var model
  @Environment(\.theme) private var theme
  @State private var word = ""
  @State private var index = 0
  @FocusState private var focus: Bool
  struct Hit: Identifiable { let id: String; let name: String; let note: String; let symbol: String; let go: () -> Void }

  var body: some View {
    let hits = self.hits
    ZStack(alignment: .top) {
      Color.black.opacity(0.3).ignoresSafeArea().onTapGesture { model.searching = false }
      VStack(spacing: 0) {
        TextField("Pages, caches, projects, apps and settings", text: $word).textFieldStyle(.plain).font(.system(size: 17)).padding(18).focused($focus)
          .onSubmit { if hits.indices.contains(index) { pick(hits[index]) } }.onChange(of: word) { index = 0 }
          .onKeyPress(.downArrow) { index = min(hits.count - 1, index + 1); return .handled }.onKeyPress(.upArrow) { index = max(0, index - 1); return .handled }
        theme.line.frame(height: 1)
        VStack(spacing: 1) {
          ForEach(Array(hits.enumerated()), id: \.element.id) { i, h in
            Button { pick(h) } label: {
              HStack(spacing: 11) { Image(systemName: h.symbol).frame(width: 20); Text(h.name).lineLimit(1).truncationMode(.middle); Spacer(); Text(h.note).font(.system(size: 12)).foregroundStyle(theme.dim) }
                .padding(.horizontal, 12).frame(height: 36).background(i == index ? theme.up : .clear, in: .rect(cornerRadius: 10, style: .continuous)).contentShape(.rect)
            }.buttonStyle(Plain()).onHover { if $0 { index = i } }
          }
          if hits.isEmpty { Text("Nothing found").foregroundStyle(theme.dim).padding(20) }
        }.padding(8)
      }.frame(width: 560).background(theme.card, in: .rect(cornerRadius: 20, style: .continuous)).compositingGroup().shadow(color: .black.opacity(0.35), radius: 40, y: 20).padding(.top, 110)
    }.onAppear { focus = true }
  }
  private func pick(_ h: Hit) { model.searching = false; h.go() }
  private var hits: [Hit] {
    var all = Page.allCases.map { p in Hit(id: p.id, name: p.name, note: "endod " + p.command, symbol: p.symbol) { model.go(p) } }
    if !word.isEmpty {
      for i in model.findings?.items ?? [] where i.section != .map {
        let page: Page = switch i.section { case .caches: .caches; case .projects: .projects; case .files: .files; case .apps: .apps; default: .startup }
        all.append(Hit(id: i.id, name: i.name, note: size(i.bytes), symbol: page.symbol) {
          if i.section == .caches { model.cacheGroup = i.group }; if i.section == .files { model.fileTab = i.group }; if i.section == .apps { model.appTab = i.group }; if page == .startup { model.startupTab = "left" }
          model.go(page); model.info = .item(i.id)
        })
      }
      all += Tweaks.all.map { t in Hit(id: "t" + t.id, name: t.name, note: t.group, symbol: Page.tweaks.symbol) { model.tweakGroup = t.group; model.go(.tweaks); model.info = .tweak(t.id) } }
      all += Intelligence.features.map { f in Hit(id: "a" + f.id, name: f.name, note: "Apple Intelligence", symbol: Page.ai.symbol) { model.go(.ai); model.info = .ai(f.id) } }
      all = all.filter { $0.name.localizedCaseInsensitiveContains(word) || $0.note.localizedCaseInsensitiveContains(word) }
    }
    return Array(all.prefix(10))
  }
}

struct MenuBar: View {
  @Environment(Model.self) private var model
  @Environment(\.openWindow) private var openWindow
  var body: some View {
    let ready = model.bytes(model.items(.caches).filter { model.selected.contains($0.id) && $0.selectable })
    VStack(alignment: .leading, spacing: 10) {
      Text("\(size(model.free)) free").font(.system(size: 16, weight: .semibold))
      Text(model.phase == .done ? "\(size(ready)) ready to clean." : "Scan to see what can go.").foregroundStyle(.secondary)
      HStack { Button("Open Endod") { openWindow(id: "main"); NSApp.activate() }; Spacer(); Button("Quit") { NSApp.terminate(nil) } }
    }.padding(16).frame(width: 250).onAppear { model.free = Disk.free() }
  }
}
