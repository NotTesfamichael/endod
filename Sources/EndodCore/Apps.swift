import AppKit
import Foundation

/// One file or folder that belongs to an app.
public struct Piece: Identifiable, Sendable, Equatable {
  public enum Kind: String, Sendable, CaseIterable {
    case app = "App", data = "App data", settings = "Settings", cache = "Caches and logs", background = "Background items"
  }
  public let path: String
  public let kind: Kind
  public let bytes: Int64
  /// True when the name proves it belongs to the app. The rest is shown, but never selected for the user.
  public let sure: Bool
  public var id: String { path }
}

extension Item {
  /// The same item with only these pieces. Paths that aren't pieces of the item are ignored.
  public func choosing(_ wanted: Set<String>) -> Item {
    guard !pieces.isEmpty else { return self }
    var item = self
    let kept = pieces.filter { wanted.contains($0.path) }
    item.paths = kept.map(\.path)
    item.bytes = kept.reduce(0) { $0 + $1.bytes }
    item.parts = kept.map { Part($0.kind == .app ? "The app" : $0.path.tilde, $0.bytes) }
    item.needsPassword = kept.contains { Apps.owner($0.path) != getuid() }
    return item
  }
  public var removesApp: Bool { pieces.contains { $0.kind == .app && paths.contains($0.path) } }
}

/// Installed apps, everything each one keeps on this Mac, and what deleted apps left behind.
enum Apps {
  /// What identifies an app when looking for its files.
  struct Identity { let id: String; let names: [String] }

  /// The contents of every folder where apps keep things, read once for all apps.
  struct Library {
    struct Place { let folder: String; let kind: Piece.Kind; let names: Bool; let entries: [String] }
    var places: [Place] = []
    /// Folders named after a company, with their contents: Application Support/Google, for example.
    var inner: [String: [String]] = [:]

    init(_ base: String, system: String = "/Library") {
      func add(_ folder: String, _ kind: Piece.Kind, names: Bool = false) {
        let entries = (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []
        if !entries.isEmpty { places.append(Place(folder: folder, kind: kind, names: names, entries: entries)) }
      }
      for root in [base + "/Library", system] {
        add(root + "/Application Support", .data, names: true)
        add(root + "/Caches", .cache, names: true)
        add(root + "/Logs", .cache, names: true)
        add(root + "/Preferences", .settings)
      }
      for (name, kind) in [("HTTPStorages", Piece.Kind.cache), ("WebKit", .data), ("Saved Application State", .settings), ("Preferences/ByHost", .settings), ("Containers", .data), ("Group Containers", .data), ("Application Scripts", .settings)] { add(base + "/Library/" + name, kind) }
      add(system + "/PrivilegedHelperTools", .background)
    }
    mutating func children(_ path: String) -> [String] {
      if let known = inner[path] { return known }
      let list = (try? FileManager.default.contentsOfDirectory(atPath: path)) ?? []
      inner[path] = list
      return list
    }
  }

  static func items(_ scan: ScanResult, base: String = home) -> [Item] {
    let folders = ["/Applications", "/Applications/Utilities", base + "/Applications"]
    var urls: [URL] = []
    for folder in folders {
      let list = ((try? FileManager.default.contentsOfDirectory(at: URL(fileURLWithPath: folder), includingPropertiesForKeys: [.isDirectoryKey])) ?? [])
      urls += list.filter { $0.pathExtension == "app" }
      // Some apps live one folder down, like Adobe's.
      for inner in list where inner.pathExtension.isEmpty && inner.hasDirectoryPath && inner.path != "/Applications/Utilities" {
        urls += ((try? FileManager.default.contentsOfDirectory(at: inner, includingPropertiesForKeys: nil)) ?? []).filter { $0.pathExtension == "app" }
      }
    }
    let infos = urls.map { NSDictionary(contentsOf: $0.appendingPathComponent("Contents/Info.plist")) as? [String: Any] ?? [:] }
    let identities = zip(urls, infos).map { identity($0, $1) }
    let library = Library(base)
    var items = [Item?](repeating: nil, count: urls.count)
    let lock = NSLock()
    DispatchQueue.concurrentPerform(iterations: urls.count) { i in
      let others = identities.enumerated().filter { $0.offset != i }.map(\.element)
      let item = make(urls[i], infos[i], identities[i], others, library, scan, base)
      lock.lock(); items[i] = item; lock.unlock()
    }
    return (items.compactMap { $0 } + orphans(identities, library, scan, base)).sorted { $0.bytes > $1.bytes }
  }

  static func identity(_ url: URL, _ info: [String: Any]) -> Identity {
    let names = [url.deletingPathExtension().lastPathComponent, info["CFBundleName"] as? String, info["CFBundleDisplayName"] as? String].compactMap { $0.map(plain) }
    let empty: Set = ["electron", "app", "helper", "launcher", "client", "desktop", "installer", "uninstall", "updater"]
    var seen = Set<String>()
    return Identity(id: (info["CFBundleIdentifier"] as? String ?? "").lowercased(), names: names.filter { $0.count > 2 && !empty.contains($0) && seen.insert($0).inserted })
  }

  private static func make(_ url: URL, _ info: [String: Any], _ me: Identity, _ others: [Identity], _ library: Library, _ scan: ScanResult, _ base: String) -> Item? {
    var link = stat()
    guard lstat(url.path, &link) == 0, link.st_mode & S_IFMT == S_IFDIR else { return nil }
    let id = info["CFBundleIdentifier"] as? String ?? ""
    var options = DiskScanner.Options()
    options.threads = 2
    let app = scan.dir(url.path)?.bytes ?? DiskScanner(options).scan(url.path).root.bytes
    var pieces = [Piece(path: url.path, kind: .app, bytes: app, sure: true)]
    pieces += Startup.files(of: id, url.path).map { Piece(path: $0, kind: .background, bytes: max(1, fileSize($0)), sure: true) }
    pieces += find(me, others, library, scan, base)
    var item = Item(id: "app:" + url.path, section: .apps, group: "installed", name: url.deletingPathExtension().lastPathComponent, bytes: 0, method: .trash, paths: [], roots: pieces.map { $0.kind == .app ? $0.path : $0.path.folder }, effect: "The app and everything checked above go to the Trash. Documents you made stay.")
    item.pieces = pieces
    item = item.choosing(Set(pieces.filter(\.sure).map(\.path)))
    let version = (info["CFBundleShortVersionString"] as? String).map { "Version \($0)" } ?? ""
    let extra = pieces.count - 1
    item.detail = [version, extra > 0 ? plural(extra, "related file") : ""].filter { !$0.isEmpty }.joined(separator: ", ")
    item.apps = id.isEmpty ? [] : [id]
    let opened = Files.lastOpened(url.path)
    item.months = months(since: opened ?? Int(link.st_birthtimespec.tv_sec))
    item.tag = opened == nil ? "Last use unknown" : age(months: item.months)
    if id == "app.endod.Endod" { item.locked = "This app"; item.lockReason = "Endod can't remove itself. Drag it to the Trash in Finder." }
    else if link.st_flags & UInt32(SF_RESTRICTED) != 0 || url.path == "/Applications/Safari.app" { item.locked = "Part of macOS"; item.lockReason = "macOS protects its own apps, so nothing can remove this one." }
    else if Safety.running(item.apps) != nil { item.tag = "Open now" }
    if id == "com.apple.dt.Xcode" { item.effect = "You can't build for Apple platforms until you install it again. Your projects stay." }
    if access(url.path + "/Contents/Library/SystemExtensions", F_OK) == 0 { item.notes.append("This app has a system extension. If it still shows in System Settings afterwards, restart your Mac.") }
    if let cask = cask(url.lastPathComponent) { item.notes.append("Homebrew installed this app. To make Homebrew forget it too, run: brew uninstall --cask --force \(cask)") }
    return item
  }

  // MARK: - Finding what belongs to an app

  static func plain(_ text: String) -> String { String(text.lowercased().unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }) }

  /// The identifier inside a file name, and whether the folder may be shared by several apps.
  static func stem(_ entry: String) -> (name: String, shared: Bool) {
    var name = entry.lowercased(), shared = false
    var changed = true
    while changed {
      changed = false
      for end in [".plist", ".savedstate", ".binarycookies", ".shipit", ".lockfile"] where name.hasSuffix(end) { name.removeLast(end.count); changed = true }
    }
    if let dot = name.firstIndex(of: "."), name.distance(from: name.startIndex, to: dot) == 10, entry.prefix(10).allSatisfy({ $0.isUppercase || $0.isNumber }) { name = String(name[name.index(after: dot)...]); shared = true }
    if name.hasPrefix("group.") { name.removeFirst(6); shared = true }
    return (name, shared)
  }

  /// true: certainly this app's. false: maybe. nil: not this app's.
  static func match(_ entry: String, _ me: Identity, _ others: [Identity], names: Bool) -> Bool? {
    let (name, shared) = stem(entry)
    let parts = me.id.split(separator: ".").count
    if parts >= 2, !me.id.hasPrefix("com.apple.") {
      if name == me.id { return true }
      if parts >= 3, name.hasPrefix(me.id + ".") || name.hasPrefix(me.id + "-") {
        // com.maker.app.beta belongs to the beta, if that is installed too.
        if others.contains(where: { $0.id.count > me.id.count && $0.id.hasPrefix(me.id) && (name == $0.id || name.hasPrefix($0.id + ".")) }) { return nil }
        return !shared
      }
    }
    guard names, !me.id.hasPrefix("com.apple.") else { return nil }
    let simple = plain(name)
    return me.names.contains { n in n == simple && !others.contains { $0.names.contains(n) } } ? true : nil
  }

  static func find(_ me: Identity, _ others: [Identity], _ library: Library, _ scan: ScanResult, _ base: String) -> [Piece] {
    guard me.id.split(separator: ".").count >= 2 || !me.names.isEmpty, !me.id.hasPrefix("com.apple.") else { return [] }
    var library = library, found: [Piece] = [], seen = Set<String>()
    func add(_ path: String, _ kind: Piece.Kind, _ sure: Bool) {
      var info = stat()
      guard lstat(path, &info) == 0, info.st_mode & S_IFMT != S_IFLNK, seen.insert("\(info.st_dev):\(info.st_ino)").inserted,
        (try? Safety.check(path, roots: [path.folder], base: base)) != nil else { return }
      let bytes = scan.dir(path)?.bytes ?? fileSize(path)
      if bytes > 0 { found.append(Piece(path: path, kind: kind, bytes: bytes, sure: sure)) }
    }
    let ids = me.id.split(separator: ".").map { plain(String($0)) }
    let maker = ids.count >= 3 ? ids[1] : ""
    for place in library.places {
      for entry in place.entries {
        let path = place.folder + "/" + entry
        if let sure = match(entry, me, others, names: place.names) { add(path, place.kind, sure); continue }
        // Application Support/Google/Chrome
        guard place.names, !maker.isEmpty, plain(entry) == maker else { continue }
        for child in library.children(path) {
          let simple = plain(child)
          let mine = me.names.contains { n in
            guard !others.contains(where: { $0.names.contains(n) }) else { return false }
            return simple == n || maker + simple == n || simple.hasPrefix(n) && simple.dropFirst(n.count).allSatisfy(\.isNumber)
          }
          if mine { add(path + "/" + child, place.kind, true) }
        }
      }
    }
    // Folders that only look related. They can hold work, so the user decides.
    let endings = ["data", "files", "support", "settings", "projects", "workspace", "plugins", "scripts"]
    for (folder, hidden) in [(base + "/Library", false), (base, true), (base + "/.config", false), (base + "/.local/share", false)] {
      for entry in library.children(folder) where entry.hasPrefix(".") == hidden {
        let simple = plain(entry)
        let related = me.names.contains { n in
          guard n.count > 3, !others.contains(where: { $0.names.contains(n) }) else { return false }
          if simple == n { return folder != base + "/Library" }
          return n.count > 4 && simple.hasPrefix(n) && endings.contains(String(simple.dropFirst(n.count)))
        }
        if related { add(folder + "/" + entry, .data, false) }
      }
    }
    return found.sorted { ($0.sure ? 1 : 0, $0.bytes) > ($1.sure ? 1 : 0, $1.bytes) }
  }

  // MARK: - Left by deleted apps

  /// Files with an app's identifier, when no app from that maker is on this Mac. Never selected for the user.
  static func orphans(_ installed: [Identity], _ library: Library, _ scan: ScanResult, _ base: String, knows: (String) -> Bool = { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil }) -> [Item] {
    func maker(_ id: String) -> String { id.split(separator: ".").prefix(2).joined(separator: ".") }
    let makers = Set(installed.map { maker($0.id) }), services = Set(Startup.jobs().filter { !$0.missing }.map { maker($0.label.lowercased()) })
    var groups: [String: [(String, Piece.Kind)]] = [:]
    let starts: Set = ["com", "org", "net", "io", "app", "dev", "co", "me", "de", "us", "eu", "fr", "uk", "jp", "cn", "ru", "ai", "tv", "md", "so", "xyz", "info", "it", "nl", "ch", "se", "pl", "br", "in", "ca", "au"]
    for place in library.places where place.folder.hasPrefix(base + "/") {
      for entry in place.entries {
        let (name, _) = stem(entry), parts = name.split(separator: ".").map(String.init)
        guard parts.count >= 3, starts.contains(parts[0]), !name.contains(" "), parts[1] != "apple", !makers.contains(maker(name)), !services.contains(maker(name)) else { continue }
        groups[parts.prefix(3).joined(separator: "."), default: []].append((place.folder + "/" + entry, place.kind))
      }
    }
    return groups.compactMap { id, files in
      guard !knows(id), !files.contains(where: { knows(stem($0.0.fileName).name) }) else { return nil }
      let pieces = files.compactMap { path, kind -> Piece? in
        var info = stat()
        guard lstat(path, &info) == 0, info.st_mode & S_IFMT != S_IFLNK, (try? Safety.check(path, roots: [path.folder], base: base)) != nil else { return nil }
        let bytes = scan.dir(path)?.bytes ?? fileSize(path)
        return bytes > 0 ? Piece(path: path, kind: kind, bytes: bytes, sure: true) : nil
      }.sorted { $0.bytes > $1.bytes }
      guard pieces.reduce(0, { $0 + $1.bytes }) >= 500_000 else { return nil }
      let real = stem(pieces[0].path.fileName).name
      var item = Item(id: "left:" + id, section: .apps, group: "left", name: title(real), detail: real, bytes: 0, method: .trash, paths: [], roots: pieces.map(\.path.folder), effect: "Endod found no app with this identifier or from the same maker. A command line tool can also use folders like these, so check the name. They go to the Trash.")
      item.pieces = pieces
      item = item.choosing(Set(pieces.map(\.path)))
      item.tag = plural(pieces.count, "file")
      return item
    }
  }

  // MARK: - Helpers

  /// com.maker.tool becomes "Maker Tool". Words like app and desktop say nothing, so they go.
  static func title(_ id: String) -> String {
    let parts = id.split(separator: ".").dropFirst().map(String.init), empty: Set = ["app", "desktop", "dev", "mac", "macos", "osx", "default", "client", "main"]
    return (parts.prefix(1) + parts.dropFirst().filter { !empty.contains($0) }).prefix(3).map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
  }

  /// The Homebrew name of an app, if Homebrew installed it.
  private static func cask(_ app: String) -> String? {
    for room in ["/opt/homebrew/Caskroom", "/usr/local/Caskroom"] {
      for token in (try? FileManager.default.contentsOfDirectory(atPath: room)) ?? [] {
        for version in (try? FileManager.default.contentsOfDirectory(atPath: room + "/" + token)) ?? [] {
          var info = stat()
          if lstat("\(room)/\(token)/\(version)/\(app)", &info) == 0 { return token }
        }
      }
    }
    return nil
  }

  static func owner(_ path: String) -> uid_t { var info = stat(); return lstat(path, &info) == 0 ? info.st_uid : getuid() }

  static func fileSize(_ path: String) -> Int64 {
    var info = stat()
    guard lstat(path, &info) == 0 else { return 0 }
    return info.st_mode & S_IFMT == S_IFDIR ? DiskScanner().scan(path).root.bytes : Int64(info.st_blocks) * 512
  }

  /// Asks an app to quit and waits. It never forces, so the app can still ask to save work.
  static func quit(_ bundleIDs: [String], _ app: String?, limit: TimeInterval = 15) -> Bool {
    func open() -> [NSRunningApplication] {
      NSWorkspace.shared.runningApplications.filter { r in
        !r.isTerminated && (bundleIDs.contains(r.bundleIdentifier ?? "") || app != nil && r.bundleURL?.path.hasPrefix(app! + "/") == true)
      }
    }
    open().forEach { $0.terminate() }
    let end = Date().addingTimeInterval(limit)
    while !open().isEmpty { if Date() > end { return false }; Thread.sleep(forTimeInterval: 0.2) }
    return true
  }
}
