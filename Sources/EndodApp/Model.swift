import AppKit
import EndodCore
import SwiftUI

@MainActor @Observable final class Model {
  enum Phase { case idle, scanning, done }
  enum Sheet: Equatable { case review([Item]), cleaning, receipt(Receipt)
    static func == (a: Sheet, b: Sheet) -> Bool {
      switch (a, b) {
      case (.review(let x), .review(let y)): x.map(\.id) == y.map(\.id)
      case (.cleaning, .cleaning), (.receipt, .receipt): true
      default: false
      }
    }
  }
  struct Toast: Equatable { var text: String; var button: String?; let id = UUID(); var action: (() -> Void)?
    static func == (a: Toast, b: Toast) -> Bool { a.id == b.id } }
  enum Info: Equatable { case item(String), selection, ai(String), tweak(String), startup(String), check(String), autopilot(Autopilot.Job), entry(String) }

  var page = Page.overview
  var phase = Phase.idle
  var findings: Findings?
  var selected = Set<String>()
  var info: Info?
  var sheet: Sheet?
  var toast: Toast?
  var searching = false
  /// Everything the cleaning window shows.
  struct Job {
    var items: [Item]
    var dry = true
    var lines: [Receipt.Line] = []
    var step = "Starting"
    var live: Int64 = 0
    var stopping = false
    let start = Date()
    var itemStart = Date()
    var total: Int64 { items.reduce(0) { $0 + $1.bytes } }
    var finished: Int64 { lines.filter(\.outcome.good).reduce(0) { $0 + $1.bytes } }
    /// From 0 to 1. Skipped items count as dealt with, so the bar always reaches the end.
    var share: Double {
      let past = items.prefix(lines.count).reduce(0) { $0 + $1.bytes }
      return min(1, (Double(past + live) / Double(max(1, total))) * 0.9 + Double(lines.count) / Double(max(1, items.count)) * 0.1)
    }
  }
  var job: Job?
  var progress: (items: Int, bytes: Int64, path: String) = (0, 0, "")
  var free = Disk.free()
  let total = Disk.total()
  var settings = EndodCore.Settings.load() {
    didSet {
      #if !SHOTS // Test builds never touch the real settings.
      if settings != oldValue { settings.save() }
      #endif
    }
  }

  // Page choices
  var cacheGroup = "dev"
  var minimumAge = 0
  var word = ""
  var sort = "size"
  var fileTab = "large"
  var appTab = "installed"
  var appWord = ""
  var appSort = "size"
  /// The files chosen for each app, when the person changed them.
  var choices: [String: Set<String>] = [:]
  var startupTab = "items"
  var tweakGroup = Tweaks.groups[0]
  var mapPath = home

  // State read from macOS
  var checks: [Guard.Check] = []
  var groups: [Startup.Group] = []
  var tweaksOn = Set<String>()
  var aiOff = Set<String>()
  var models: [Intelligence.ModelState] = []
  var entries: [History.Entry] = []
  var jobsOn = Set<Autopilot.Job>()
  /// What the next profile will turn off. Differs from aiOff until the user approves it.
  var aiDraft = Set<String>()
  var tweakDraft = Set<String>()
  var deleteWhenApproved = false
  var busy: String?
  var active = true

  private var engine: Engine?
  private var stopCleaning = false
  private var mapCache: (String, [Dir], [Item])?
  private var waiting: Task<Void, Never>?

  init() { refresh(first: true) }

  var tool: String { Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/endod").path }
  var dry: Bool { get { settings.dryRun } set { settings.dryRun = newValue } }

  // MARK: - Reading state

  func refresh(first: Bool = false) {
    free = Disk.free()
    Task.detached(priority: .userInitiated) {
      Profile.refresh()
      let checks = Guard.run(), groups = Startup.groups(Startup.jobs())
      let tweaks = Set(Tweaks.all.filter(Tweaks.applied).map(\.id))
      let off = Set(Intelligence.features.filter { Intelligence.state($0) == .off }.map(\.id))
      let models = Intelligence.modelStates(), entries = History.shared.entries()
      let jobs = Set(Autopilot.Job.allCases.filter(Autopilot.isOn))
      await MainActor.run {
        self.checks = checks; self.groups = groups; self.tweaksOn = tweaks; self.models = models; self.entries = entries; self.jobsOn = jobs
        let changed = self.aiOff != off
        self.aiOff = off
        if first || changed {
          self.aiDraft = off
          self.tweakDraft = tweaks.filter { Tweaks.find($0)?.usesProfile == true }
        }
        if changed && self.deleteWhenApproved && !off.isEmpty { self.deleteWhenApproved = false; self.deleteModels() }
      }
    }
  }

  func items(_ section: EndodCore.Section) -> [Item] { findings?.items(section) ?? [] }
  func item(_ id: String) -> Item? {
    if let found = findings?.item(id) { return found }
    return map().1.first { $0.id == id }
  }
  func pending(_ page: Page) -> Bool { phase == .scanning || (page.section.map { findings?.pending.contains($0) == true } ?? false) }

  /// Everything the review button on this page would clean.
  var picked: [Item] {
    guard let section = page.section else { return [] }
    let list = section == .map ? map().1 : items(section)
    return list.filter { selected.contains($0.id) && $0.selectable }.map(chosen)
  }
  func chosen(_ item: Item) -> Item { choices[item.id].map(item.choosing) ?? item }
  func bytes(_ items: [Item]) -> Int64 { items.reduce(0) { $0 + $1.bytes } }
  var projects: [Item] {
    items(.projects).filter { $0.locked == nil && $0.months >= minimumAge && (word.isEmpty || $0.detail.localizedCaseInsensitiveContains(word)) }
      .sorted { sort == "name" ? $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending : sort == "age" ? $0.months > $1.months : $0.bytes > $1.bytes }
  }
  func map() -> ([Dir], [Item]) {
    guard let findings else { return ([], []) }
    if let c = mapCache, c.0 == mapPath { return (c.1, c.2) }
    let (dirs, items) = Engine.map(findings, mapPath)
    let left = dirs.filter { !removed.contains("map:" + $0.path) }
    mapCache = (mapPath, left, items)
    return (left, items)
  }

  // MARK: - Moving around

  func go(_ page: Page) {
    guard page != self.page else { return }
    #if SHOTS
    print("go", page, NSApp.currentEvent.map { "\($0.type.rawValue) at \($0.locationInWindow)" } ?? "")
    #endif
    // Pages change at once, with no fade: it's quicker, and nothing has to draw twice.
    var now = Transaction(); now.disablesAnimations = true
    // Sizes popping up belong to the page they came from.
    Play.shared.pops.removeAll()
    withTransaction(now) { self.page = page; info = nil }
  }
  func show(_ info: Info) { withAnimation(.smoothly) { self.info = self.info == info ? nil : info } }
  func toggle(_ item: Item) {
    guard item.selectable else { show(.item(item.id)); return }
    if !selected.insert(item.id).inserted { selected.remove(item.id) }
    summarize()
    if item.section == .caches { settings.chosen = items(.caches).filter { selected.contains($0.id) && !$0.method.permanentChoice }.map(\.id) }
  }
  /// With several things selected, the details describe the whole selection.
  func summarize() {
    let many = picked.count > 1
    if !many, info == .selection { withAnimation(.smoothly) { info = nil } }
  }
  func say(_ text: String, button: String? = nil, action: (() -> Void)? = nil) {
    let toast = Toast(text: text, button: button, action: action)
    withAnimation(.bouncy) { self.toast = toast }
    Task { try? await Task.sleep(for: .seconds(button == nil ? 4 : 8)); if self.toast == toast { withAnimation(.smoothly) { self.toast = nil } } }
  }
  private func dryToast(_ what: String) {
    say("Dry run is on, so nothing changed. \(what)", button: "Turn off dry run") { self.dry = false; self.toast = nil }
  }

  // MARK: - Scanning

  func scan() {
    guard phase != .scanning else { return }
    withAnimation(.smoothly) { phase = .scanning; info = nil }
    selected = []; seen = []; lastPending = .max; mapCache = nil; removed = []
    progress = (0, 0, "")
    let engine = Engine()
    self.engine = engine
    live = false
    following?.cancel()
    // Starts before the scan, so nothing that changes meanwhile is missed.
    watcher = Watcher([home, "/Applications", "/Library/LaunchAgents", "/Library/LaunchDaemons"])
    let poll = Task {
      while !Task.isCancelled { self.progress = engine.progress(); try? await Task.sleep(for: .milliseconds(80)) }
    }
    Task.detached(priority: .userInitiated) {
      let result = engine.scan { part in Task { @MainActor in self.receive(part) } }
      await MainActor.run {
        poll.cancel()
        if let result { self.receive(result); self.follow() } else { withAnimation(.smoothly) { self.phase = self.findings == nil ? .idle : .done } }
      }
    }
  }
  func stopScan() { engine?.stop() }

  private var lastPending = Int.max
  private var seen = Set<String>()
  private func receive(_ part: Findings) {
    // Parts can arrive out of order. One with more pages left is older.
    guard part.pending.count < lastPending else { return }
    lastPending = part.pending.count
    let chosen = Set(settings.chosen)
    for item in part.items where seen.insert(item.id).inserted && item.selectable {
      if item.section == .caches && !chosen.isEmpty ? chosen.contains(item.id) : item.recommended { selected.insert(item.id) }
    }
    mapCache = nil
    if !part.groups.isEmpty { groups = part.groups }
    withAnimation(.smoothly) {
      findings = part
      if !part.pending.contains(.caches) { phase = .done; free = Disk.free() }
    }
    if part.pending.isEmpty { follow() }
  }

  // MARK: - Staying in step with the disk

  private var watcher: Watcher?
  private var syncing = false
  private var following: Task<Void, Never>?
  private(set) var live = false

  /// Watches the disk after a scan, so changes made in Finder or Terminal show up here.
  private func follow() {
    live = true
    following?.cancel()
    following = Task {
      while !Task.isCancelled {
        try? await Task.sleep(for: .seconds(2))
        if NSApp.isActive || sheet == .cleaning { sync() }
      }
    }
  }
  func sync(soon: Bool = false) {
    guard !syncing, phase == .done, sheet != .cleaning, let watcher, let now = findings, now.pending.isEmpty else { return }
    let changed = watcher.take()
    if changed.isEmpty { return }
    syncing = true
    let engine = Engine()
    Task.detached(priority: .utility) {
      let patch = engine.patch(now, changed)
      await MainActor.run { if !patch.isEmpty, self.findings?.scan.root === now.scan.root { Engine.apply(patch) } }
      let next = patch.matters || patch.projects || patch.apps ? engine.update(now, patch) : nil
      await MainActor.run {
        self.syncing = false
        // A new scan may have started meanwhile. Its result is newer.
        guard self.phase == .done, let current = self.findings, current.scan.root === now.scan.root else { return }
        self.free = Disk.free()
        guard let next else { return }
        withAnimation(.smoothly) {
          self.mapCache = nil
          self.findings = next
          self.groups = next.groups
          let ids = Set(next.items.map(\.id))
          self.selected = self.selected.filter { ids.contains($0) || $0.hasPrefix("map:") }
          while self.mapPath != home, next.scan.dir(self.mapPath) == nil { self.mapPath = self.mapPath.folder }
          if case .item(let id) = self.info, !ids.contains(id), !id.hasPrefix("map:") { self.info = nil }
          if self.info == .selection, self.picked.count < 2 { self.info = nil }
        }
      }
    }
  }

  // MARK: - Cleaning

  func review(_ items: [Item]? = nil) {
    let list = items ?? picked
    guard !list.isEmpty, sheet == nil else { return }
    withAnimation(.smoothly) { sheet = .review(list.sorted { $0.bytes > $1.bytes }) }
  }
  /// `real` cleans this once, even when dry run is on.
  func clean(_ items: [Item], real: Bool = false, forever: Bool = false) {
    stopCleaning = false
    var cleaner = Cleaner(dry: dry && !real)
    cleaner.forever = forever
    job = Job(items: items, dry: cleaner.dry)
    withAnimation(.smoothly) { sheet = .cleaning }
    Task.detached(priority: .userInitiated) {
      let receipt = cleaner.run(items, stop: { DispatchQueue.main.sync { self.stopCleaning } }) { _, _ in
        DispatchQueue.main.async { self.job?.live = 0; self.job?.itemStart = .now }
        if cleaner.dry { Thread.sleep(forTimeInterval: 0.05) }
      } live: { now in
        DispatchQueue.main.async { self.job?.step = now.step; self.job?.live = now.bytes }
      } done: { line in
        DispatchQueue.main.async { withAnimation(.smoothly) { self.job?.lines.append(line); self.job?.live = 0 } }
      }
      await MainActor.run {
        withAnimation(.smoothly) {
          self.sheet = .receipt(receipt)
          if !receipt.dry {
            let done = Set(receipt.lines.filter(\.outcome.good).map(\.id))
            // An app that was only reset is still installed.
            let reset = Set(items.filter { $0.id.hasPrefix("app:") && !$0.removesApp }.map(\.id))
            self.findings?.items.removeAll { done.contains($0.id) && !reset.contains($0.id) }
            done.forEach { self.choices[$0] = nil }
            self.selected.subtract(done)
            self.info = nil
            self.mapCache = nil
            self.removed.formUnion(done)
          }
        }
        self.refresh()
        self.sync(soon: true)
      }
    }
  }
  private var removed = Set<String>()
  func stopAfterThis() { stopCleaning = true; job?.stopping = true }

  // MARK: - Settings

  /// Asks for Touch ID or the Mac's password, then makes the change. Cancelling changes nothing.
  /// The reason finishes the sentence "Endod is trying to …". A change that needs an administrator
  /// skips this, because macOS asks for the password itself and two prompts would ask twice.
  func approved(_ reason: String, admin: Bool = false, _ change: @escaping @MainActor () -> Void) {
    if admin { change(); return }
    Task.detached(priority: .userInitiated) {
      let yes = Approval.ask(reason)
      await MainActor.run { if yes { change() } else { self.say("Nothing changed.") } }
    }
  }

  func set(_ tweak: Tweak, _ on: Bool) {
    if tweak.usesProfile { if on { tweakDraft.insert(tweak.id) } else { tweakDraft.remove(tweak.id) }; return }
    guard !dry else { dryToast(on ? "It would set \(tweak.changes.map(\.words).joined(separator: ", "))." : "It would put the old value back."); return }
    approved("\(on ? "turn on" : "turn off") \(tweak.name)") { self.apply(tweak, on) }
  }
  private func apply(_ tweak: Tweak, _ on: Bool) {
    do {
      if on { try Tweaks.apply(tweak, history: .shared); tweaksOn.insert(tweak.id) } else { try Tweaks.undo(tweak, history: .shared); tweaksOn.remove(tweak.id) }
      say(on ? "\(tweak.name) is on. \(tweak.note)" : "\(tweak.name) is back to how it was.")
      entries = History.shared.entries()
    } catch { say(error.localizedDescription) }
  }
  func isOn(_ tweak: Tweak) -> Bool { tweak.usesProfile ? tweakDraft.contains(tweak.id) : tweaksOn.contains(tweak.id) }

  func set(_ group: Startup.Group, _ on: Bool) {
    guard !dry else { dryToast("It would turn \(on ? "on" : "off") \(plural(group.jobs.count, "item")) of \(group.name)."); return }
    approved("turn \(on ? "on" : "off") \(group.name) at login", admin: group.needsPassword) { self.apply(group, on) }
  }
  private func apply(_ group: Startup.Group, _ on: Bool) {
    busy = group.id
    Task.detached {
      let problem: String?
      do { try Startup.set(group, on: on); problem = nil } catch { problem = error.localizedDescription }
      await MainActor.run { self.busy = nil; self.say(problem ?? "\(group.name) is \(on ? "on" : "off")."); self.refresh() }
    }
  }
  func touchForSudo(_ on: Bool) {
    guard !dry else { dryToast(on ? "It would let administrator changes take Touch ID." : "It would make administrator changes ask for the password again."); return }
    Task.detached {
      let problem: String?
      do { try Guard.setTouchForSudo(on); problem = nil } catch { problem = error.localizedDescription }
      await MainActor.run { self.say(problem ?? (on ? "Touch ID is on for administrator changes." : "Administrator changes ask for the password again.")); self.refresh() }
    }
  }
  func firewall() {
    guard !dry else { dryToast("It would turn the firewall on."); return }
    approved("turn on the firewall", admin: true) { self.applyFirewall() }
  }
  private func applyFirewall() {
    Task.detached {
      let problem: String?
      do { try Guard.turnOnFirewall(); problem = nil } catch { problem = error.localizedDescription }
      await MainActor.run { self.say(problem ?? "The firewall is on."); self.refresh() }
    }
  }
  func set(_ job: Autopilot.Job, _ on: Bool) {
    approved("turn \(on ? "on" : "off") \(job.name.lowercased())") { self.apply(job, on) }
  }
  private func apply(_ job: Autopilot.Job, _ on: Bool) {
    do {
      try Autopilot.set(job, on: on, tool: tool, settings: settings)
      if on { jobsOn.insert(job) } else { jobsOn.remove(job) }
      say(on ? "\(job.name) is on.\(job == .sweep && dry ? " Dry run is on, so it only reports until you turn that off." : "")" : "\(job.name) is off.")
    } catch { say(error.localizedDescription) }
  }
  func undo(_ entry: History.Entry) {
    let admin = entry.kind == .startup && groups.first(where: { $0.id == entry.subject })?.needsPassword == true
    approved("undo \(entry.title)", admin: admin) { self.applyUndo(entry) }
  }
  private func applyUndo(_ entry: History.Entry) {
    do {
      switch entry.kind {
      case .tweak: if let tweak = entry.subject.flatMap(Tweaks.find) { try Tweaks.undo(tweak, history: .shared) }
      case .startup:
        guard let group = groups.first(where: { $0.id == entry.subject }) else { throw Problem("\(entry.title) is no longer installed.") }
        try Startup.set(group, on: entry.detail.contains("off")); try History.shared.markUndone(entry.id)
      default: try History.shared.putBack(entry)
      }
      say("\(entry.title) is back.")
    } catch { say(error.localizedDescription) }
    refresh()
  }

  // MARK: - Apple Intelligence and the profile

  var profileWaiting: Bool { aiDraft != aiOff || tweakDraft != tweaksOn.filter { Tweaks.find($0)?.usesProfile == true } }

  /// Makes the profile for the current choices and waits for the user to approve it.
  func offerProfile(thenDelete: Bool = false) {
    let count = aiDraft.count + tweakDraft.count
    guard !dry else { dryToast("It would make a profile with \(plural(count, "setting"))\(thenDelete ? ", then delete the AI models" : "")."); return }
    approved("change \(plural(count, "setting")) with a profile") { self.applyProfile(count, thenDelete) }
  }
  private func applyProfile(_ count: Int, _ thenDelete: Bool) {
    do {
      if count == 0 {
        Profile.openSettings()
        say("Remove the Endod profile in System Settings to turn everything back on.")
      } else {
        try Profile.offer(aiOff: aiDraft, tweaks: tweakDraft)
        settings.aiOff = aiDraft; settings.profileTweaks = tweakDraft
        say("Approve the Endod profile in System Settings, then come back here.")
      }
      deleteWhenApproved = thenDelete
      waiting?.cancel()
      waiting = Task { for _ in 0..<150 { try? await Task.sleep(for: .seconds(2)); if Task.isCancelled || !self.profileWaiting { return }; self.checkProfile() } }
    } catch { say(error.localizedDescription) }
  }
  private func checkProfile() {
    Profile.refresh()
    let off = Set(Intelligence.features.filter { Intelligence.state($0) == .off }.map(\.id))
    let tweaks = Set(Tweaks.all.filter { $0.usesProfile && Tweaks.applied($0) }.map(\.id))
    if off == aiDraft && tweaks == tweakDraft { refresh() }
  }
  var unusedModels: [Intelligence.Model] { Intelligence.unused(off: aiOff) }
  func turnOffAI() { aiDraft = Set(Intelligence.features.map(\.id)); if aiOff == aiDraft { deleteModels() } else { offerProfile(thenDelete: true) } }
  func deleteModels() {
    let list = unusedModels
    guard !list.isEmpty else { say("Turn the features off first. Otherwise macOS downloads the models again."); return }
    guard !dry else { dryToast("It would delete: \(list.map(\.name).joined(separator: ", ").lowercased())."); return }
    approved("delete the Apple Intelligence models") { self.applyDelete(list) }
  }
  private func applyDelete(_ list: [Intelligence.Model]) {
    busy = "models"
    Task.detached(priority: .userInitiated) {
      let result = Intelligence.delete(list)
      try? History.shared.add(.init(kind: .models, title: "Apple Intelligence models", detail: result.summary, bytes: result.freed))
      await MainActor.run { self.busy = nil; self.say(result.summary); self.refresh() }
    }
  }

  // MARK: - Small helpers

  func reveal(_ path: String) { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)]) }
  func open(_ pane: String) { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:" + pane)!) }
  func copy(_ text: String) { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(text, forType: .string); say("Copied.") }

}

extension EndodCore.Method {
  /// Things Autopilot never does, even when they're selected by hand.
  var permanentChoice: Bool { [.trash, .emptyTrash, .snapshots].contains(self) }
}
