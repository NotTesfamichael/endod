import AppKit
import Foundation

/// Programs that macOS starts in the background, grouped by the app or company they belong to.
public enum Startup {
  public struct Job: Sendable {
    public let file: String
    public let label: String
    public let program: String?
    public let when: String
    /// Starts for the whole Mac, before anyone logs in.
    public let daemon: Bool
    public var enabled: Bool
    public var missing: Bool
    var shared: Bool { file.hasPrefix("/Library") }
  }
  public struct Group: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let jobs: [Job]
    public let effect: String
    public var enabled: Bool { jobs.contains(where: \.enabled) }
    public var needsPassword: Bool { jobs.contains(where: \.daemon) }
    public var vpn: Bool
  }

  static let folders = [(home + "/Library/LaunchAgents", false), ("/Library/LaunchAgents", false), ("/Library/LaunchDaemons", true)]

  public static func jobs() -> [Job] {
    let off = disabled("gui/\(getuid())"), offSystem = disabled("system")
    return folders.flatMap { folder, daemon in
      ((try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []).filter { $0.hasSuffix(".plist") }.sorted().compactMap { name -> Job? in
        let path = folder + "/" + name
        guard let data = FileManager.default.contents(atPath: path), let plist = (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any],
          let label = plist["Label"] as? String, !label.hasPrefix("com.apple."), !label.hasPrefix("app.endod.")
        else { return nil }
        let program = plist["Program"] as? String ?? (plist["ProgramArguments"] as? [String])?.first
        let gone = program.map { $0.hasPrefix("/") && surelyMissing($0) } ?? false
        return Job(file: path, label: label, program: program, when: when(plist, daemon), daemon: daemon, enabled: !(daemon ? offSystem : off).contains(label), missing: gone)
      }
    }
  }

  /// Missing only counts when the disk it was on is connected.
  static func surelyMissing(_ path: String) -> Bool {
    if path.hasPrefix("/Volumes/"), let disk = path.split(separator: "/").dropFirst().first, access("/Volumes/\(disk)", F_OK) != 0 { return false }
    var info = stat()
    return lstat(path, &info) != 0 && errno == ENOENT
  }

  static func when(_ plist: [String: Any], _ daemon: Bool) -> String {
    if let seconds = plist["StartInterval"] as? Int {
      let (n, unit) = seconds >= 86400 ? (seconds / 86400, "day") : seconds >= 3600 ? (seconds / 3600, "hour") : (max(1, seconds / 60), "minute")
      return n == 1 ? "Every \(unit)" : "Every \(n) \(unit)s"
    }
    if plist["StartCalendarInterval"] != nil { return "On a schedule" }
    if plist["KeepAlive"] as? Bool == true { return "Always running" }
    if plist["RunAtLoad"] as? Bool == true || plist["KeepAlive"] != nil { return daemon ? "When the Mac starts" : "When you log in" }
    if plist["WatchPaths"] != nil || plist["QueueDirectories"] != nil { return "When a file changes" }
    return "When an app asks for it"
  }

  private static func disabled(_ domain: String) -> Set<String> {
    let text = Shell.run("/bin/launchctl", ["print-disabled", domain], limit: 10).output
    return Set(text.split(separator: "\n").compactMap { line in
      guard line.hasSuffix("=> disabled") || line.hasSuffix("=> true") else { return nil }
      return line.split(separator: "\"").dropFirst().first.map(String.init)
    })
  }

  // MARK: - Groups

  public static func groups(_ jobs: [Job]) -> [Group] {
    let named = Dictionary(grouping: jobs.filter { !$0.missing }) { owner($0) }
    return named.map { name, jobs in
      let text = jobs.map { $0.label + ($0.program ?? "") }.joined().lowercased()
      let vpn = ["vpn", "warp", "wireguard", "tailscale", "zerotier"].contains { text.contains($0) }
      let updater = jobs.allSatisfy { j in ["update", "keystone"].contains { j.label.lowercased().contains($0) } }
      let effect = vpn ? "Your VPN stops and can't connect until you turn this on again."
        : updater ? "\(name) no longer updates itself. Update it by hand to stay safe."
        : "Anything \(name) does in the background stops, such as updates, syncing or helper features. The app may ask you to turn it on again."
      return Group(id: name, name: name, jobs: jobs, effect: effect, vpn: vpn)
    }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
  }

  /// The app that contains the program, or else the company in the label.
  private static func owner(_ job: Job) -> String {
    if let program = job.program, let range = program.range(of: ".app/") {
      let app = String(program[..<range.lowerBound])
      let outer = app.range(of: ".app/").map { String(app[..<$0.lowerBound]) } ?? app
      if !outer.contains("/Application Support/") || outer.fileName.count > 2 { return outer.fileName }
    }
    let parts = job.label.split(separator: ".").map(String.init)
    if parts.count >= 2, ["com", "org", "io", "net", "app", "dev", "co", "us", "ai", "me", "homebrew"].contains(parts[0].lowercased()) {
      if parts[0] == "homebrew", parts.count > 2 { return "Homebrew " + parts[2...].joined(separator: ".") }
      return parts[1].prefix(1).uppercased() + parts[1].dropFirst()
    }
    return job.label
  }

  /// Files that start something belonging to this app.
  static func files(of id: String, _ app: String) -> [String] {
    cached.filter { job in
      (job.program?.hasPrefix(app + "/") ?? false) || (!id.isEmpty && id.split(separator: ".").count > 2 && (job.label == id || job.label.hasPrefix(id + ".")))
    }.map(\.file)
  }
  private static let cached = jobs()

  // MARK: - Turning on and off

  public static func set(_ group: Group, on: Bool, history: History = .shared) throws {
    let user = group.jobs.filter { !$0.daemon }, system = group.jobs.filter(\.daemon)
    let word = on ? "enable" : "disable"
    var entry = History.Entry(kind: .startup, title: group.name, detail: on ? "Turned on at startup" : "Turned off at startup", subject: group.id)
    entry.commands = group.jobs.map { "launchctl \(word) \($0.daemon ? "system" : "gui/\(getuid())")/\($0.label)" }
    try history.add(entry)
    // The password comes first, so cancelling changes nothing at all.
    if !system.isEmpty {
      var commands = system.map { ["/bin/launchctl", word, "system/" + $0.label] }
      // Stopping fails when the job isn't running, which is fine.
      commands += system.map { ["/bin/sh", "-c", on ? "/bin/launchctl bootstrap system \"$1\" 2>/dev/null; true" : "/bin/launchctl bootout \"system/$1\" 2>/dev/null; true", "sh", on ? $0.file : $0.label] }
      let answer = Shell.admin(commands, reason: "Endod wants to turn \(on ? "on" : "off") background items of \(group.name).")
      guard answer.ok else { try? history.remove(entry.id); throw Problem(answer.output) }
    }
    let domain = "gui/\(getuid())"
    for job in user {
      Shell.run("/bin/launchctl", [word, domain + "/" + job.label], limit: 10)
      Shell.run("/bin/launchctl", on ? ["bootstrap", domain, job.file] : ["bootout", domain + "/" + job.label], limit: 10)
    }
    let now = disabled(domain).union(disabled("system"))
    let wrong = group.jobs.filter { now.contains($0.label) == on }
    if !wrong.isEmpty { throw Problem("macOS didn't change \(wrong.map(\.label).joined(separator: ", ")).") }
  }

  /// Files that start a program that no longer exists.
  static func leftovers(_ jobs: [Job]) -> [Item] {
    Dictionary(grouping: jobs.filter(\.missing)) { owner($0) }.map { name, jobs in
      var item = Item(id: "leftover:" + name, section: .leftovers, name: name, detail: "The program is gone", bytes: jobs.reduce(0) { $0 + max(1, Apps.fileSize($1.file)) }, method: .trash, paths: jobs.map(\.file), roots: folders.map(\.0), effect: "It tries to start a program that no longer exists.")
      item.tag = plural(jobs.count, "file")
      item.parts = jobs.map { Part($0.file.fileName, Apps.fileSize($0.file)) }
      item.needsPassword = jobs.contains(where: \.shared)
      item.recommended = true
      return item
    }.sorted { $0.name < $1.name }
  }
}
