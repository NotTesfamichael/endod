import Foundation

/// Small scheduled jobs that run the `endod` command as the user. All off until turned on.
public enum Autopilot {
  public enum Job: String, CaseIterable, Identifiable, Sendable {
    case sweep, low, tweaks
    public var id: String { rawValue }
    public var name: String {
      switch self {
      case .sweep: "Clean up every week"
      case .low: "Warn me when space is low"
      case .tweaks: "Keep my tweaks after updates"
      }
    }
    public var detail: String {
      switch self {
      case .sweep: "Only the caches you chose. Open apps are skipped, and the Trash is never emptied."
      case .low: "Checks once an hour and tells you at most once a day."
      case .tweaks: "When you log in, puts back any tweak that macOS reset."
      }
    }
    var label: String { "app.endod." + rawValue }
    var file: String { home + "/Library/LaunchAgents/\(label).plist" }
  }

  public static func isOn(_ job: Job) -> Bool { FileManager.default.fileExists(atPath: job.file) }

  static func plist(_ job: Job, tool: String, settings: Settings) -> [String: Any] {
    var plist: [String: Any] = ["Label": job.label, "ProgramArguments": [tool, "cron", "run", job.rawValue], "ProcessType": "Background", "LowPriorityIO": true]
    switch job {
    case .sweep: plist["StartCalendarInterval"] = ["Weekday": settings.sweepDay - 1, "Hour": settings.sweepHour, "Minute": 0]
    case .low: plist["StartInterval"] = 3600
    case .tweaks: plist["RunAtLoad"] = true
    }
    return plist
  }

  public static func set(_ job: Job, on: Bool, tool: String, settings: Settings) throws {
    let domain = "gui/\(getuid())"
    Shell.run("/bin/launchctl", ["bootout", domain + "/" + job.label], limit: 10)
    if !on {
      if isOn(job) { try FileManager.default.removeItem(atPath: job.file) }
      return
    }
    if job == .sweep && settings.chosen.isEmpty { throw Problem("Choose at least one cache first, on the Caches page.") }
    guard access(tool, X_OK) == 0 else { throw Problem("Endod can't find its own command. Move Endod to Applications and open it again.") }
    try FileManager.default.createDirectory(atPath: job.file.folder, withIntermediateDirectories: true)
    let data = try PropertyListSerialization.data(fromPropertyList: plist(job, tool: tool, settings: settings), format: .xml, options: 0)
    try data.write(to: URL(fileURLWithPath: job.file), options: .atomic)
    let answer = Shell.run("/bin/launchctl", ["bootstrap", domain, job.file], limit: 10)
    if !answer.ok { try? FileManager.default.removeItem(atPath: job.file); throw Problem("macOS didn't accept the schedule: \(answer.output)") }
  }

  /// What the weekly clean-up may touch: chosen caches that rebuild, and nothing from the Trash.
  public static func allowed(_ items: [Item], _ settings: Settings) -> [Item] {
    items.filter { $0.section == .caches && settings.chosen.contains($0.id) && $0.selectable && ![.trash, .emptyTrash, .snapshots].contains($0.method) }
  }

  public static func run(_ job: Job) -> String {
    var settings = Settings.load()
    switch job {
    case .sweep:
      guard let findings = Engine().scan() else { return "The scan stopped." }
      let receipt = Cleaner(dry: settings.dryRun).run(allowed(findings.items, settings))
      let text = receipt.title + (settings.dryRun ? ". Dry run is on, so nothing was removed." : ".")
      notify("Weekly clean-up", text)
      return text
    case .low:
      let free = Disk.free()
      guard free < Int64(settings.lowLimit) * 1_000_000_000 else { return "\(size(free)) free." }
      guard Date().timeIntervalSince(settings.lastWarning) > 86400 else { return "Already warned today." }
      settings.lastWarning = Date(); settings.save()
      notify("\(size(free)) free on this Mac", "Open Endod to see what can go.")
      return "Warned."
    case .tweaks:
      let wanted = Set(History.shared.entries().filter { $0.kind == .tweak && !$0.undone }.compactMap(\.subject))
      let reset = Tweaks.all.filter { wanted.contains($0.id) && !$0.usesProfile && !Tweaks.applied($0) }
      for tweak in reset { for c in tweak.changes { Tweaks.write(c.domain, c.key, c.value.object) } }
      for name in Set(reset.compactMap(\.restart)) { Shell.run("/usr/bin/killall", [name]) }
      if !reset.isEmpty { notify("Tweaks put back", reset.map(\.name).joined(separator: ", ")) }
      return reset.isEmpty ? "Every tweak is still in place." : "Put back \(plural(reset.count, "tweak"))."
    }
  }

  private static func notify(_ title: String, _ text: String) {
    Shell.run("/usr/bin/osascript", ["-e", "on run argv", "-e", "display notification (item 2 of argv) with title (item 1 of argv)", "-e", "end run", title, text], limit: 10)
  }
}
