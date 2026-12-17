import CoreServices
import Foundation

/// Tells Endod which folders changed on disk, so a scan stays correct after it ends.
public final class Watcher {
  private var stream: FSEventStreamRef?
  private let queue = DispatchQueue(label: "endod.watch")
  private let lock = NSLock()
  private var changed: [String: Bool] = [:]

  public init(_ folders: [String]) {
    var context = FSEventStreamContext(version: 0, info: Unmanaged.passUnretained(self).toOpaque(), retain: nil, release: nil, copyDescription: nil)
    let callback: FSEventStreamCallback = { _, info, count, paths, flags, _ in
      let me = Unmanaged<Watcher>.fromOpaque(info!).takeUnretainedValue()
      let list = unsafeBitCast(paths, to: NSArray.self) as! [String]
      me.lock.lock()
      for i in 0..<count {
        var path = list[i]
        if path.count > 1, path.hasSuffix("/") { path.removeLast() }
        let all = flags[i] & UInt32(kFSEventStreamEventFlagMustScanSubDirs) != 0
        me.changed[path] = me.changed[path] == true || all
      }
      me.lock.unlock()
    }
    stream = FSEventStreamCreate(nil, callback, &context, folders as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 0.5, UInt32(kFSEventStreamCreateFlagUseCFTypes))
    if let stream { FSEventStreamSetDispatchQueue(stream, queue); FSEventStreamStart(stream) }
  }
  deinit { if let stream { FSEventStreamStop(stream); FSEventStreamInvalidate(stream); FSEventStreamRelease(stream) } }

  /// Changed folders since the last call. true means everything inside may have changed.
  public func take() -> [String: Bool] {
    lock.lock(); defer { lock.unlock() }
    let out = changed
    changed = [:]
    return out
  }
}

/// New facts about the folders that changed. Made in the background, then put into the scan in one quick step.
public struct Patch {
  struct Change { let dir: Dir; let added: [Dir]; let gone: Set<String>; let bytes: Int64; let files: Int; let newest: Int; let markers: Markers }
  var changes: [Change] = []
  /// A project or its node_modules came, went or changed.
  public var projects = false
  /// A folder appeared or disappeared, or sizes moved by more than a megabyte.
  public var matters = false
  public var apps = false
  public var isEmpty: Bool { changes.isEmpty && !apps }
}

extension Engine {
  /// Reads only the folders that changed. Doesn't touch the scan yet.
  public func patch(_ findings: Findings, _ changed: [String: Bool]) -> Patch {
    var out = Patch(), exists: [String: Bool] = [:], targets: [ObjectIdentifier: (Dir, Bool)] = [:]
    func there(_ path: String) -> Bool {
      if let known = exists[path] { return known }
      var info = stat()
      let yes = lstat(path, &info) == 0 && info.st_mode & S_IFMT == S_IFDIR
      exists[path] = yes
      return yes
    }
    let root = findings.scan.root, start = base + "/"
    for (path, all) in changed {
      if path.hasPrefix("/Applications") || path.hasPrefix("/Library/Launch") || path.hasPrefix(base + "/Applications") { out.apps = true }
      guard path == base || path.hasPrefix(start) else { continue }
      if skips(findings).contains(where: { Safety.inside(path, $0) }) { continue }
      // Walk down to the deepest folder that is in the scan and still on disk.
      var dir = root, full = base, complete = true
      for part in path.dropFirst(start.count).split(separator: "/") {
        full += "/" + part
        guard there(full), let next = dir.child(String(part)) else { complete = false; break }
        dir = next
      }
      let key = ObjectIdentifier(dir)
      targets[key] = (dir, targets[key]?.1 == true || (all && complete && dir !== root))
    }
    for (dir, all) in targets.values {
      // A folder inside one that is read again completely needs no work of its own.
      var up = dir.parent, covered = false
      while let d = up { if targets[ObjectIdentifier(d)]?.1 == true { covered = true; break }; up = d.parent }
      if covered { continue }
      let path = dir.path
      guard let now = DiskScanner.one(path) else { continue }
      let old = all ? [] : Set(dir.children.map(\.name)), new = Set(now.children.map(\.name))
      let skipped = skips(findings)
      let added = now.children.filter { !old.contains($0.name) && !skipped.contains(path + "/" + $0.name) }.map { child -> Dir in
        let tree = DiskScanner().scan(path + "/" + child.name).root
        tree.name = child.name
        return tree
      }
      let gone = all ? Set(dir.children.map(\.name)) : old.subtracting(new)
      let own = dir.bytes - dir.children.reduce(0) { $0 + $1.bytes }
      if added.isEmpty && gone.isEmpty && own == now.bytes && dir.markers == now.markers { continue }
      out.changes.append(.init(dir: dir, added: added, gone: gone, bytes: now.bytes, files: now.files, newest: now.newest, markers: now.markers))
      if !added.isEmpty || !gone.isEmpty || abs(own - now.bytes) > 1_000_000 { out.matters = true }
      if dir.markers != now.markers || path.contains("/node_modules") || gone.contains("node_modules") || added.contains(where: holdsProject) || dir.children.contains(where: { gone.contains($0.name) && holdsProject($0) }) { out.projects = true }
    }
    return out
  }

  private func skips(_ findings: Findings) -> [String] {
    (["Library/CloudStorage", "Library/Mobile Documents"] + (findings.fullAccess ? [] : ["Library/Containers", "Library/Group Containers"])).map { base + "/" + $0 }
  }
  private func holdsProject(_ dir: Dir) -> Bool { dir.name == "node_modules" || dir.markers.contains(.packageJSON) || dir.children.contains(where: holdsProject) }

  /// Puts a patch into the scan. Call this where nothing else reads the scan at the same time.
  public static func apply(_ patch: Patch) {
    for c in patch.changes {
      let own = c.dir.bytes - c.dir.children.reduce(0) { $0 + $1.bytes }, ownFiles = c.dir.files - c.dir.children.reduce(0) { $0 + $1.files }
      let lost = c.dir.children.filter { c.gone.contains($0.name) }
      let bytes = c.bytes - own + c.added.reduce(0) { $0 + $1.bytes } - lost.reduce(0) { $0 + $1.bytes }
      let files = c.files - ownFiles + c.added.reduce(0) { $0 + $1.files } - lost.reduce(0) { $0 + $1.files }
      c.added.forEach { $0.parent = c.dir }
      c.dir.children = c.dir.children.filter { !c.gone.contains($0.name) } + c.added
      c.dir.newest = c.newest; c.dir.markers = c.markers
      var up: Dir? = c.dir
      while let d = up { d.bytes += bytes; d.files += files; up = d.parent }
    }
  }

  /// Works the lists out again after a patch. Only the pages that can have changed.
  public func update(_ findings: Findings, _ patch: Patch) -> Findings {
    var found = findings
    func replace(_ section: Section, _ list: [Item]) { found.items = found.items.filter { $0.section != section } + list }
    if patch.matters { replace(.caches, Caches.items(found.scan, base: base)) }
    if patch.projects { replace(.projects, Projects.items(found.scan, base: base)) }
    if patch.apps {
      let jobs = Startup.jobs()
      replace(.apps, Apps.items(found.scan, base: base)); replace(.leftovers, Startup.leftovers(jobs)); found.groups = Startup.groups(jobs)
    }
    func gone(_ path: String) -> Bool { var info = stat(); return lstat(path, &info) != 0 && errno == ENOENT }
    found.items = found.items.compactMap { item in
      if item.section == .files {
        if let keeps = item.keeps, gone(keeps) { return nil }
        let left = item.paths.filter { !gone($0) }
        if left.isEmpty { return nil }
        if left.count == item.paths.count { return item }
        var item = item
        item.bytes = item.bytes / Int64(item.paths.count) * Int64(left.count)
        item.paths = left; item.detail = plural(left.count, "extra copy", "extra copies")
        item.parts = item.parts.filter { p in !p.name.hasPrefix("Goes: ") || left.contains { "Goes: " + $0.tilde == p.name } }
        return item
      }
      if item.section == .apps, !item.pieces.isEmpty {
        if let app = item.pieces.first(where: { $0.kind == .app }), gone(app.path) { return nil }
        let left = item.pieces.filter { !gone($0.path) }
        if left.isEmpty { return nil }
        if left.count == item.pieces.count { return item }
        var item = item
        item.pieces = left
        return item.choosing(Set(item.paths))
      }
      return item
    }
    return found
  }
}
