import EndodCore
import SwiftUI

/// Details about whatever is open on the right.
struct Panel: View {
  @Environment(Model.self) private var model
  @Environment(\.theme) private var theme
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) { content }.padding(18).frame(maxWidth: .infinity, alignment: .leading)
    }
    .scrollBounceBehavior(.basedOnSize).card().padding(EdgeInsets(top: 2, leading: 0, bottom: 14, trailing: 18))
  }

  @ViewBuilder private var content: some View {
    switch model.info {
    case .item(let id): if let item = model.item(id) { if item.pieces.isEmpty { self.item(item) } else { app(item) } }
    case .selection: selection(model.picked)
    case .ai(let id): if let f = Intelligence.features.first(where: { $0.id == id }) { ai(f) }
    case .tweak(let id): if let t = Tweaks.find(id) { tweak(t) }
    case .startup(let id): if let g = model.groups.first(where: { $0.id == id }) { startup(g) }
    case .check(let id): if let c = model.checks.first(where: { $0.id == id }) { check(c) }
    case .autopilot(let job): autopilot(job)
    case .entry(let id): if let e = model.entries.first(where: { $0.id == id }) { entry(e) }
    case nil: EmptyView()
    }
  }

  private func head(_ title: String, _ text: String) -> some View {
    HStack(alignment: .top) {
      VStack(alignment: .leading, spacing: 3) {
        Text(title).font(.system(size: 17, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
        if !text.isEmpty { Text(text).font(.system(size: 12)).foregroundStyle(theme.dim).textSelection(.enabled).pointer(.text).fixedSize(horizontal: false, vertical: true) }
      }
      Spacer(minLength: 6)
      Button { withAnimation(.smoothly) { model.info = nil } } label: { Image(systemName: "xmark") }.buttonStyle(Round()).accessibilityLabel("Close details").padding(.top, -5)
    }
  }
  private func part<V: View>(_ title: String, @ViewBuilder _ body: () -> V) -> some View {
    VStack(alignment: .leading, spacing: 7) { Text(title).font(.system(size: 12.5, weight: .semibold)); body() }
  }
  private func words(_ text: String) -> some View { Text(text).font(.system(size: 12.5)).foregroundStyle(theme.dim).fixedSize(horizontal: false, vertical: true) }

  /// Everything that is selected on this page, together.
  @ViewBuilder private func selection(_ list: [Item]) -> some View {
    let big = list.sorted { $0.bytes > $1.bytes }, rest = big.dropFirst(6), trash = list.filter { $0.method == .trash }.count
    let word = model.page == .projects ? "project" : model.page == .apps ? "app" : model.page == .files ? "file" : "item"
    let recent = model.page == .projects ? list.filter { $0.months < 1 } : []
    head(model.page == .files ? plural(list.count, "item") + " selected" : plural(list.count, word) + " selected", "")
    Text(size(model.bytes(list))).font(.system(size: 28, weight: .bold)).tracking(-0.6).contentTransition(.numericText())
    if !recent.isEmpty { part("You worked on \(recent.count == 1 ? "one of these" : "\(recent.count) of these") this month") { words(recent.prefix(5).map(\.name).joined(separator: ", ") + (recent.count > 5 ? " and \(recent.count - 5) more" : "") + ". You need to install again before you can run \(recent.count == 1 ? "it" : "them").") } }
    part("Biggest ones") { Bars(parts: big.prefix(6).map { Part($0.name, $0.bytes) } + (rest.isEmpty ? [] : [Part("\(rest.count) more", model.bytes(Array(rest)))])).id(list.count) }
    Facts2(rows: [("Goes to", trash == list.count ? "Trash" : trash == 0 ? "Deleted for good" : "\(trash) to the Trash, \(list.count - trash) deleted"), ("Undo", trash == list.count ? "Until you empty the Trash" : trash == 0 ? "Not needed, they rebuild" : "Only what is in the Trash")])
    HStack {
      Button(list.contains(where: \.removesApp) ? "Uninstall" : "Review") { model.review() }.buttonStyle(Pill(main: true))
      Button("Clear selection") { model.selected.subtract(list.map(\.id)); model.summarize() }.buttonStyle(Pill())
    }
  }

  /// An app, with a checkbox for every file that belongs to it.
  @ViewBuilder private func app(_ i: Item) -> some View {
    let now = model.chosen(i), picked = Set(now.paths), left = i.group == "left"
    HStack(alignment: .top, spacing: 12) {
      if !left { AppIcon(path: i.pieces[0].path, side: 46) }
      VStack(alignment: .leading, spacing: 2) { Text(i.name).font(.system(size: 17, weight: .semibold)).fixedSize(horizontal: false, vertical: true); Text(i.detail).font(.system(size: 12)).foregroundStyle(theme.dim).textSelection(.enabled).pointer(.text) }
      Spacer(minLength: 4)
      Button { withAnimation(.smoothly) { model.info = nil } } label: { Image(systemName: "xmark") }.buttonStyle(Round()).accessibilityLabel("Close details").padding(.top, -5)
    }
    VStack(alignment: .leading, spacing: 2) {
      Text(size(now.bytes)).font(.system(size: 28, weight: .bold)).tracking(-0.6).contentTransition(.numericText())
      Text(left ? "\(plural(picked.count, "item")) chosen" : i.tag == "Last use unknown" || i.tag == "Open now" ? i.tag : "Last used: \(i.tag.lowercased())").font(.system(size: 12)).foregroundStyle(theme.dim)
    }
    if i.locked != nil { part("Why you can't remove it") { words(i.lockReason) } } else {
      HStack {
        Button(left ? "Move to Trash" : "Uninstall") { model.review([now]) }.buttonStyle(Pill(main: true)).disabled(picked.isEmpty || !left && !now.removesApp)
        if !left, i.pieces.contains(where: { $0.sure && $0.kind != .app && $0.kind != .background }) {
          Button("Reset") { model.review([i.choosing(Set(i.pieces.filter { $0.sure && $0.kind != .app && $0.kind != .background }.map(\.path)))]) }.buttonStyle(Pill()).help("Removes its settings and data, and keeps the app.")
        }
        Button { model.reveal(i.pieces[0].path) } label: { Image(systemName: "folder") }.buttonStyle(Round()).help("Show in Finder").accessibilityLabel("Show in Finder")
      }
      ForEach(Piece.Kind.allCases, id: \.self) { kind in
        let list = i.pieces.filter { $0.kind == kind && $0.sure }
        if !list.isEmpty { part(kind.rawValue) { pieces(list, i, picked) } }
      }
      let maybe = i.pieces.filter { !$0.sure }
      if !maybe.isEmpty { part("Might belong to this app") { words("The name is similar. These can hold your own work, so look inside before you choose them."); pieces(maybe, i, picked) } }
      if !i.notes.isEmpty { part("Good to know") { ForEach(i.notes, id: \.self) { words($0).textSelection(.enabled) } } }
      words(i.effect)
    }
  }
  private func pieces(_ list: [Piece], _ i: Item, _ picked: Set<String>) -> some View {
    VStack(spacing: 0) {
      ForEach(list) { p in
        if p.id != list.first?.id { theme.line.frame(height: 1) }
        Button {
          var next = picked
          if !next.insert(p.path).inserted { next.remove(p.path) }
          withAnimation(.smoothly) { model.choices[i.id] = next }
        } label: {
          HStack(spacing: 10) {
            Check(on: picked.contains(p.path))
            VStack(alignment: .leading, spacing: 1) { Text(p.path.fileName).lineLimit(1).truncationMode(.middle); Text(p.path.folder.tilde).font(.system(size: 10.5)).foregroundStyle(theme.dim).lineLimit(1).truncationMode(.middle) }
              .frame(maxWidth: .infinity, alignment: .leading)
            Text(size(p.bytes)).foregroundStyle(theme.dim).monospacedDigit().frame(width: 56, alignment: .trailing)
          }.font(.system(size: 12)).padding(.vertical, 7)
        }.buttonStyle(Plain()).help(p.path.tilde).accessibilityAddTraits(picked.contains(p.path) ? .isSelected : [])
          .contextMenu { Button("Show in Finder") { model.reveal(p.path) } }
      }
    }.padding(.horizontal, 12).background(theme.well, in: .rect(cornerRadius: 13, style: .continuous))
  }

  @ViewBuilder private func item(_ i: Item) -> some View {
    head(i.name, i.paths.count == 1 || i.section == .apps ? i.paths.first?.tilde ?? "" : i.detail)
    VStack(alignment: .leading, spacing: 2) {
      Text(i.tag == "Size unknown" ? "Size unknown" : size(i.bytes)).font(.system(size: 28, weight: .bold)).tracking(-0.6)
      if !i.tag.isEmpty, i.locked == nil { Text(i.tag + (i.section == .projects ? ", last change to the project" : "")).font(.system(size: 12)).foregroundStyle(theme.dim) }
    }
    if let locked = i.locked { part(locked == "Needs access" ? "Why it's empty" : "Why you can't select this") { words(i.lockReason) } }
    if !i.parts.isEmpty { part(i.section == .apps ? "What gets removed" : i.group == "copies" ? "Copies" : "What's inside") { Bars(parts: i.parts) } }
    if i.locked == nil {
      part("If you remove it") {
        words(i.effect)
        Facts2(rows: [("Goes to", i.method == .trash ? "Trash" : "Deleted for good"), ("Undo", i.method == .trash ? "Until you empty the Trash" : i.method == .emptyTrash || i.method == .snapshots ? "No" : "Not needed, it rebuilds"), i.needsPassword ? ("Password", "Asks once") : nil, i.manager.map { ("Package manager", $0.rawValue) }, i.manager.map { ("Lockfile", $0.lockfile) }].compactMap { $0 })
      }
      if let m = i.manager, let project = i.project { part("To get it back") { Code(lines: ["cd \(project.tilde)", m.install]) } }
      else if i.method != .trash { part("Endod runs") { Code(lines: i.command) } }
    }
    HStack {
      if i.selectable { Button(model.selected.contains(i.id) ? "Keep it" : "Select it") { model.toggle(i) }.buttonStyle(Pill(main: !model.selected.contains(i.id))) }
      if i.locked == "Needs access" { Button("Open System Settings") { model.open("com.apple.settings.PrivacySecurity.extension?Privacy_AllFiles") }.buttonStyle(Pill(main: true)) }
      if let path = i.paths.first { Button("Show in Finder") { model.reveal(path) }.buttonStyle(Pill()) }
    }
  }

  @ViewBuilder private func ai(_ f: Intelligence.Feature) -> some View {
    let now = !model.aiOff.contains(f.id)
    head(f.name, f.detail)
    Facts2(rows: [("Now", now ? "On" : "Off"), ("Needs", f.needs), ("Undo", "Any time")])
    part("Settings Endod changes") { if f.keys.isEmpty { words("This one has no setting. Endod blocks its model from downloading and deletes it.") } else { Code(lines: f.keys) } }
    if !f.models.isEmpty { part("Models it uses") { words(Intelligence.models.filter { f.models.contains($0.id) }.map(\.name).joined(separator: ", ") + ". A model can be deleted only when every feature that uses it is off.") } }
  }

  @ViewBuilder private func tweak(_ t: Tweak) -> some View {
    let on = model.isOn(t)
    head(t.name, t.detail)
    if !t.note.isEmpty { part("Good to know") { words(t.note) } }
    Facts2(rows: [("Now", model.tweaksOn.contains(t.id) ? "On" : "Off"), ("Restarts", t.restart ?? "Nothing"), ("You approve", t.usesProfile ? "A profile in System Settings" : "Nothing"), ("Undo", t.usesProfile ? "Any time" : "Puts your old value back")])
    part("What changes") { Code(lines: t.changes.map(\.words)) }
    Button(on ? "Turn off" : "Turn on") { model.set(t, !on) }.buttonStyle(Pill(main: !on))
  }

  @ViewBuilder private func startup(_ g: Startup.Group) -> some View {
    head(g.name, plural(g.jobs.count, "item"))
    part("If you turn it off") { words(g.effect) }
    part("Files and when they start") { Facts2(rows: g.jobs.map { ($0.file.fileName, $0.when + ($0.enabled ? "" : ", off")) }, stacked: true) }
    Facts2(rows: [("Now", g.enabled ? "On" : "Off"), ("Password", g.needsPassword ? "Needed" : "Not needed"), ("Undo", "Turn it back on")])
    HStack {
      Button(g.enabled ? "Turn off" : "Turn on") { model.set(g, !g.enabled) }.buttonStyle(Pill(main: !g.enabled)).disabled(model.busy != nil)
      if let file = g.jobs.first?.file { Button("Show in Finder") { model.reveal(file) }.buttonStyle(Pill()) }
    }
  }

  @ViewBuilder private func check(_ c: Guard.Check) -> some View {
    head(c.name, c.what)
    if !c.keys.isEmpty { part("Files in ~/.ssh") { Facts2(rows: c.keys.map { ($0.0, $0.1) }) } }
    else if !c.answer.isEmpty { part("What macOS answered") { Code(lines: [c.answer]) } }
    part("How Endod checks") { Code(lines: [c.command]) }
    part(c.good == false ? "To fix it" : "Where to change it") { words(c.fix) }
    HStack {
      if c.id == "firewall" && c.good == false { Button("Turn on firewall") { model.firewall() }.buttonStyle(Pill(main: true)) }
      if c.id != "ssh" && c.id != "sip" { Button("Open System Settings") { model.open(c.id == "firewall" ? "com.apple.Network-Settings.extension?Firewall" : c.id == "xprotect" ? "com.apple.Software-Update-Settings.extension" : "com.apple.settings.PrivacySecurity.extension") }.buttonStyle(Pill()) }
    }
  }

  @ViewBuilder private func autopilot(_ job: Autopilot.Job) -> some View {
    @Bindable var model = model
    let on = model.jobsOn.contains(job)
    head(job.name, job.detail)
    if job == .sweep {
      part("When") {
        Picker("Day", selection: $model.settings.sweepDay) { ForEach(1...7, id: \.self) { Text(Calendar.current.weekdaySymbols[$0 - 1]).tag($0) } }
        Picker("Time", selection: $model.settings.sweepHour) { ForEach(0..<24, id: \.self) { Text("\($0):00").tag($0) } }
      }
      let list = model.items(.caches).filter { model.settings.chosen.contains($0.id) }
      part("What it cleans") {
        if !list.isEmpty { Bars(parts: list.sorted { $0.bytes > $1.bytes }.prefix(8).map { Part($0.name, $0.bytes) }) }
        words(model.settings.chosen.isEmpty ? "Nothing yet. Choose caches on the Caches page first." : "\(plural(model.settings.chosen.count, "cache")) you chose on the Caches page.")
      }
    }
    if job == .low { part("Warn below") { Picker("Free space", selection: $model.settings.lowLimit) { ForEach([10, 20, 50, 100], id: \.self) { Text("\($0) GB").tag($0) } } } }
    Facts2(rows: [("Now", on ? "On" : "Off"), ("Runs as", "You, without administrator rights"), ("Internet", "Not used")])
    Button(on ? "Turn off" : "Turn on") { model.set(job, !on) }.buttonStyle(Pill(main: !on))
      .onChange(of: model.settings) { old, new in if on && (old.sweepDay != new.sweepDay || old.sweepHour != new.sweepHour) { model.set(job, true) } }
  }

  @ViewBuilder private func entry(_ e: History.Entry) -> some View {
    head(e.title, e.detail)
    Facts2(rows: [("When", e.date.formatted(date: .abbreviated, time: .shortened)), e.bytes > 0 ? ("Size", size(e.bytes)) : nil, ("Undo", e.undone ? "Already put back" : e.canUndo ? "Available" : "Not needed")].compactMap { $0 })
    if !e.moved.isEmpty { part("Where it was") { Code(lines: e.moved.map(\.from.tilde)) } }
    else if !e.commands.isEmpty { part("What ran") { Code(lines: e.commands) } }
    if e.canUndo { Button(e.moved.isEmpty ? "Undo" : "Put back") { model.undo(e) }.buttonStyle(Pill(main: true)) }
  }
}
