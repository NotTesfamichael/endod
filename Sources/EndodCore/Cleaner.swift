import Foundation

public struct Receipt: Sendable {
  public enum Outcome: Sendable, Equatable { case done(String), skipped(String), failed(String)
    public var text: String { switch self { case .done(let t), .skipped(let t), .failed(let t): t } }
    public var good: Bool { if case .done = self { true } else { false } }
  }
  public struct Line: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let bytes: Int64
    public let outcome: Outcome
    public let trashed: Bool
    public init(id: String, name: String, bytes: Int64, outcome: Outcome, trashed: Bool) {
      self.id = id; self.name = name; self.bytes = bytes; self.outcome = outcome; self.trashed = trashed
    }
  }
  public var lines: [Line] = []
  public var dry = false
  /// How much the disk's free space really grew.
  public var gained: Int64 = 0
  public var deleted: Int64 { lines.filter { $0.outcome.good && !$0.trashed }.reduce(0) { $0 + $1.bytes } }
  public var trashed: Int64 { lines.filter { $0.outcome.good && $0.trashed }.reduce(0) { $0 + $1.bytes } }

  public var title: String {
    let total = deleted + trashed
    if dry { return total > 0 ? "\(size(total)) would go" : "Nothing would change" }
    if deleted > 0 && trashed > 0 { return "\(size(deleted)) freed, \(size(trashed)) in the Trash" }
    if trashed > 0 { return "\(size(trashed)) moved to the Trash" }
    return deleted > 0 ? "\(size(deleted)) freed" : "Nothing was removed"
  }
}

/// What is happening to one item right now.
public struct Live: Sendable {
  public let step: String
  /// Freed so far. While another tool does the work this is the change in free space, so it's an estimate.
  public let bytes: Int64
}

/// Removes items. This is the only place that does.
public struct Cleaner {
  public var dry = true
  public var history: History = .shared
  public var base = home
  /// Uninstalls delete for good instead of leaving the app in the Trash. The person chooses this each time; it can't be undone.
  public var forever = false
  /// Asks the person before an app is uninstalled. Replaced in tests.
  public var approve: (String) -> Bool = Approval.ask
  public init(dry: Bool = true) { self.dry = dry }

  public func run(_ items: [Item], stop: () -> Bool = { false }, progress: (Item, Int) -> Void = { _, _ in }, live: @escaping @Sendable (Live) -> Void = { _ in }, done: (Receipt.Line) -> Void = { _ in }) -> Receipt {
    var receipt = Receipt()
    receipt.dry = dry
    if !dry, (try? history.ready()) == nil {
      receipt.lines = items.map { .init(id: $0.id, name: $0.name, bytes: 0, outcome: .failed("Endod can't write its history, so it removed nothing."), trashed: false) }
      return receipt
    }
    // Uninstalling always asks first. Apps with system files ask through macOS's administrator prompt instead.
    let apps = items.filter { $0.removesApp && !$0.needsPassword && $0.locked == nil }
    let how = forever ? " and delete it for good" : ""
    if !dry, !apps.isEmpty, !approve(apps.count == 1 ? "uninstall \(apps[0].name)\(how)" : "uninstall \(plural(apps.count, "app"))\(how)") {
      receipt.lines = items.map { .init(id: $0.id, name: $0.name, bytes: 0, outcome: .skipped("You didn't confirm, so nothing changed"), trashed: false) }
      return receipt
    }
    let before = Disk.free()
    for (i, item) in items.enumerated() {
      if stop() { break }
      progress(item, i)
      let (bytes, outcome) = one(item, live)
      receipt.lines.append(.init(id: item.id, name: item.name, bytes: bytes, outcome: outcome, trashed: item.method == .trash && !(forever && item.removesApp)))
      done(receipt.lines.last!)
    }
    receipt.gained = max(0, Disk.free() - before)
    return receipt
  }

  private func one(_ item: Item, _ live: @escaping @Sendable (Live) -> Void) -> (Int64, Receipt.Outcome) {
    if let label = item.locked { return (0, .skipped(label)) }
    if let app = Safety.running(item.apps) {
      // Uninstalling needs the app closed. Everything else leaves open apps alone.
      guard !item.pieces.isEmpty else { return (0, .skipped("\(app) is open")) }
      if !dry {
        live(Live(step: "Asking \(app) to quit", bytes: 0))
        guard Apps.quit(item.apps, item.pieces.first { $0.kind == .app }?.path) else { return (0, .skipped("\(app) didn't quit. Save your work in it and try again.")) }
      }
    }
    if let keeps = item.keeps {
      var info = stat()
      guard lstat(keeps, &info) == 0, info.st_mode & S_IFMT == S_IFREG, Int64(info.st_size) == item.keepsLength else { return (0, .skipped("The copy that should stay is gone or changed")) }
    }
    live(Live(step: "Checking that nothing is using it", bytes: 0))
    do {
      let contents = item.method != .trash
      for path in item.paths { try Safety.check(path, roots: item.roots, contents: contents, base: base) }
      if [.trash, .emptyTrash, .oldLogs].contains(item.method) == false, item.method != .snapshots, let app = Safety.openBy(item.paths) {
        return (0, .skipped("\(app) is using it"))
      }
      if dry, item.removesApp { return (item.bytes, .done(forever ? "Would be uninstalled and deleted for good" : "Would be uninstalled, \(plural(item.paths.count, "item")) to the Trash")) }
      if dry { return (item.bytes, .done(item.method == .trash ? "Would go to the Trash" : "Would be deleted")) }
      return try act(item, live)
    } catch { return (0, .failed(error.localizedDescription)) }
  }

  private func act(_ item: Item, _ live: @escaping @Sendable (Live) -> Void) throws -> (Int64, Receipt.Outcome) {
    var entry = History.Entry(kind: .cleaned, title: item.name, detail: "", subject: item.id, commands: item.command)
    var bytes: Int64 = 0
    var note = "Deleted"
    switch item.method {
    case .delete, .emptyTrash, .oldLogs:
      let limit = Int(Date().timeIntervalSince1970) - 7 * 86400
      var failed = 0, reason = ""
      live(Live(step: "Deleting files", bytes: 0))
      for path in item.paths {
        let earlier = bytes
        let out = try Remover.empty(path, keep: item.method == .oldLogs ? { $0.st_mtimespec.tv_sec >= limit } : nil) { live(Live(step: "Deleting files", bytes: earlier + $0)) }
        bytes += out.bytes; failed += out.failed
        if reason.isEmpty { reason = out.firstError }
      }
      if failed > 0 {
        note = "Deleted, except \(plural(failed, "item")): \(reason)"
        if bytes == 0 { return (0, .failed("macOS didn't allow it: \(reason)")) }
      }
    case .tool(let tool, let arguments):
      guard let program = Shell.find(tool) else { throw Problem("\(tool) isn't installed any more.") }
      let before = measure(item.paths)
      let step = "Running " + ([tool.fileName] + arguments).joined(separator: " "), free = Disk.free(), most = item.bytes
      live(Live(step: step, bytes: 0))
      let timer = DispatchSource.makeTimerSource(queue: .global())
      timer.schedule(deadline: .now() + 0.3, repeating: 0.3)
      timer.setEventHandler { live(Live(step: step, bytes: min(most, max(0, Disk.free() - free)))) }
      timer.resume()
      let answer = Shell.run(program, arguments, limit: 900)
      timer.cancel()
      bytes = max(0, before - measure(item.paths))
      if !answer.ok { throw Problem("\(tool) stopped: \(answer.output.split(separator: "\n").last.map(String.init) ?? "no message")") }
      note = bytes > 0 ? "Cleaned by \(tool)" : "\(tool) found nothing to remove"
    case .snapshots:
      live(Live(step: "Deleting snapshots", bytes: 0))
      let before = Disk.free()
      var failed = 0
      for date in Caches.snapshotDates() where !Shell.run("/usr/bin/tmutil", ["deletelocalsnapshots", date], limit: 120).ok { failed += 1 }
      if failed > 0 { throw Problem("macOS kept \(plural(failed, "snapshot")).") }
      bytes = max(0, Disk.free() - before)
    case .trash:
      live(Live(step: item.needsPassword ? "Waiting for your password, then moving to the Trash" : "Moving to the Trash", bytes: 0))
      entry.kind = .trashed
      let (moved, problems) = try trash(item)
      entry.moved = moved
      let gone = Set(moved.map(\.from))
      bytes = item.pieces.isEmpty ? item.bytes : item.pieces.filter { gone.contains($0.path) }.reduce(0) { $0 + $1.bytes }
      note = item.removesApp ? "Uninstalled, \(plural(moved.count, "item")) in the Trash" : "Moved to the Trash"
      if forever && item.removesApp {
        // It went to the Trash by the usual checked route; now just those items are deleted from there.
        live(Live(step: "Deleting for good", bytes: 0))
        let left = erase(moved)
        // Whatever couldn't be deleted is still in the Trash, so History can still put that part back.
        entry.kind = left.isEmpty ? .cleaned : .trashed; entry.moved = left
        note = left.isEmpty ? "Uninstalled and deleted for good" : "Uninstalled. \(plural(moved.count - left.count, "item")) deleted for good, \(plural(left.count, "item")) still in the Trash"
      }
      if !problems.isEmpty { note += ". \(plural(problems.count, "file")) stayed: \(problems[0])" }
    }
    entry.bytes = bytes
    entry.detail = note
    try history.add(entry)
    return (bytes, .done(note))
  }

  private func trash(_ item: Item) throws -> ([Moved], [String]) {
    var moved: [Moved] = [], problems: [String] = []
    var admin: [String] = []
    func stopJob(_ path: String) {
      if path.hasPrefix(home + "/Library/LaunchAgents/") { Shell.run("/bin/launchctl", ["bootout", "gui/\(getuid())", path], limit: 10) }
    }
    do {
      // The password comes first, so cancelling it changes nothing.
      if item.needsPassword { admin = item.paths.filter { Apps.owner($0) != getuid() } }
      for path in admin { try Safety.check(path, roots: item.roots, base: base) }
      if !admin.isEmpty {
        let stamp = Int(Date().timeIntervalSince1970)
        var commands: [[String]] = [], targets: [Moved] = []
        for path in admin {
          let name = path.fileName as NSString
          let target = home + "/.Trash/\(name.deletingPathExtension) \(stamp)" + (name.pathExtension.isEmpty ? "" : "." + name.pathExtension)
          if path.hasPrefix("/Library/LaunchDaemons/") {
            commands.append(["/bin/sh", "-c", "/bin/launchctl bootout system \"$1\" 2>/dev/null; true", "sh", path])
          }
          commands.append(["/bin/mv", "-n", path, target])
          targets.append(Moved(from: path, to: target, asAdmin: true))
        }
        let answer = Shell.admin(commands, reason: "Endod wants to move \(item.name) to the Trash.")
        let done = targets.filter { FileManager.default.fileExists(atPath: $0.to) && !FileManager.default.fileExists(atPath: $0.from) }
        moved += done
        if done.count < targets.count {
          let reason = answer.ok ? "macOS didn't let Endod move it." : answer.output
          let app = item.pieces.first { $0.kind == .app }?.path
          if item.pieces.isEmpty || done.isEmpty || targets.contains(where: { $0.from == app && !done.map(\.from).contains($0.from) }) { throw Problem(reason) }
          problems += targets.filter { !done.map(\.from).contains($0.from) }.map { "\($0.from.tilde): \(reason)" }
        }
      }
      for path in item.paths {
        var info = stat()
        guard lstat(path, &info) == 0, !(item.needsPassword && info.st_uid != getuid()) else { continue }
        stopJob(path)
        do {
          // Checked a second time, right before it moves.
          try Safety.check(path, roots: item.roots, base: base)
          moved.append(Moved(from: path, to: try Remover.trash(path), asAdmin: false))
        } catch {
          // Without the app itself, its files must stay. One stubborn file doesn't stop the rest.
          guard !item.pieces.isEmpty, item.pieces.first(where: { $0.kind == .app })?.path != path else {
            throw item.removesApp ? Problem("macOS didn't let Endod remove the app. Turn Endod on in System Settings, Privacy & Security, App Management, then try again. (\(error.localizedDescription))") : error
          }
          problems.append("\(path.tilde): \(error.localizedDescription)")
        }
      }
    } catch {
      // Keep a record of what did move, so it can be put back.
      if !moved.isEmpty {
        try? history.add(.init(kind: .trashed, title: item.name, detail: "Partly moved to the Trash", subject: item.id, moved: moved))
        throw Problem("Only part of it moved to the Trash. Put it back from History. \(error.localizedDescription)")
      }
      throw error
    }
    guard !moved.isEmpty else { throw Problem(problems.first ?? "It's already gone.") }
    return (moved, problems)
  }

  /// Deletes items this uninstall just moved into the Trash. Returns the ones that are still there.
  /// Files Endod moved itself are deleted through open handles; files that needed an administrator to move
  /// are deleted with the same approval, and only from inside the Trash.
  private func erase(_ moved: [Moved]) -> [Moved] {
    let trash = home + "/.Trash/"
    var left: [Moved] = [], admin: [Moved] = []
    for m in moved {
      guard m.to.hasPrefix(trash), !m.to.dropFirst(trash.count).contains("/") else { left.append(m); continue }
      if m.asAdmin { admin.append(m); continue }
      if let out = try? Remover.erase(m.to), out.failed == 0 { continue }
      left.append(m)
    }
    if !admin.isEmpty {
      _ = Shell.admin(admin.map { ["/bin/rm", "-rf", "--", $0.to] }, reason: "Endod wants to delete the app it just uninstalled.")
      left += admin.filter { var info = stat(); return lstat($0.to, &info) == 0 }
    }
    return left
  }

  private func measure(_ paths: [String]) -> Int64 { paths.reduce(0) { $0 + Apps.fileSize($1) } }
}

public enum Disk {
  public static func free() -> Int64 { var s = statfs(); return statfs(home, &s) == 0 ? Int64(s.f_bavail) * Int64(s.f_bsize) : 0 }
  public static func total() -> Int64 { var s = statfs(); return statfs(home, &s) == 0 ? Int64(s.f_blocks) * Int64(s.f_bsize) : 1 }
}
