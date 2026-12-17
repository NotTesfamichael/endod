import AppKit
import Foundation

/// Installed apps and what each one leaves behind.
enum Apps {
  static func items(_ scan: ScanResult, base: String = home) -> [Item] {
    let folders = ["/Applications", "/Applications/Utilities", base + "/Applications"]
    var urls: [URL] = []
    for folder in folders {
      urls += ((try? FileManager.default.contentsOfDirectory(at: URL(fileURLWithPath: folder), includingPropertiesForKeys: nil)) ?? []).filter { $0.pathExtension == "app" }
    }
    // Names used by more than one app can't decide who owns a folder.
    let names = Dictionary(grouping: urls) { $0.deletingPathExtension().lastPathComponent.lowercased() }
    var items = [Item?](repeating: nil, count: urls.count)
    let lock = NSLock()
    DispatchQueue.concurrentPerform(iterations: urls.count) { i in
      let item = make(urls[i], scan, base, unique: names[urls[i].deletingPathExtension().lastPathComponent.lowercased()]?.count == 1)
      lock.lock(); items[i] = item; lock.unlock()
    }
    return items.compactMap { $0 }.sorted { $0.bytes > $1.bytes }
  }

  private static func make(_ url: URL, _ scan: ScanResult, _ base: String, unique: Bool) -> Item? {
    var link = stat()
    guard lstat(url.path, &link) == 0, link.st_mode & S_IFMT == S_IFDIR else { return nil }
    let info = NSDictionary(contentsOf: url.appendingPathComponent("Contents/Info.plist")) as? [String: Any] ?? [:]
    let id = info["CFBundleIdentifier"] as? String ?? ""
    let name = url.deletingPathExtension().lastPathComponent
    var options = DiskScanner.Options()
    options.threads = 2
    let app = scan.dir(url.path)?.bytes ?? DiskScanner(options).scan(url.path).root.bytes
    let left = leftovers(id, name, base, unique: unique).map { path -> (String, Int64) in
      (path, scan.dir(path)?.bytes ?? fileSize(path))
    }.filter { $0.1 > 0 }
    let services = Startup.files(of: id, url.path)
    var item = Item(id: "app:" + url.path, section: .apps, name: name, detail: "", bytes: app + left.reduce(0) { $0 + $1.1 }, method: .trash, paths: [url.path] + left.map(\.0) + services, roots: [url.path] + left.map { $0.0.folder } + ["/Library/LaunchAgents", "/Library/LaunchDaemons", base + "/Library/LaunchAgents"], effect: "The app and the folders listed here go to the Trash. Documents you made stay.")
    var parts = [String]()
    if !left.isEmpty { parts.append(plural(left.count, "other folder or file", "other folders and files")) }
    if !services.isEmpty { parts.append(plural(services.count, "background item")) }
    item.detail = parts.isEmpty ? (info["CFBundleShortVersionString"] as? String).map { "Version \($0)" } ?? "App only" : parts.joined(separator: ", ")
    item.parts = [Part("The app", app)] + left.sorted { $0.1 > $1.1 }.map { Part($0.0.tilde, $0.1) } + services.map { Part($0.tilde, max(1, fileSize($0))) }
    item.apps = id.isEmpty ? [] : [id]
    item.needsPassword = link.st_uid != getuid() || services.contains { $0.hasPrefix("/Library") }
    let opened = Files.lastOpened(url.path)
    item.months = months(since: opened ?? Int(link.st_birthtimespec.tv_sec))
    item.tag = opened == nil ? "Last use unknown" : age(months: item.months)
    if id == "app.endod.Endod" { item.locked = "This app"; item.lockReason = "Endod can't remove itself. Drag it to the Trash in Finder." }
    else if link.st_flags & UInt32(SF_RESTRICTED) != 0 || url.path == "/Applications/Safari.app" { item.locked = "Part of macOS"; item.lockReason = "macOS protects its own apps, so nothing can remove this one." }
    else if Safety.running(item.apps) != nil { item.tag = "Open now"; item.caution = true; item.effect += " Quit it first. Endod skips apps that are open." }
    if id == "com.apple.dt.Xcode" { item.effect = "You can't build for Apple platforms until you install it again. Your projects stay." }
    return item
  }

  /// Folders that carry the app's own identifier. A folder with only the app's name counts in
  /// Application Support and Logs, when no other installed app has that name.
  static func leftovers(_ id: String, _ name: String, _ base: String, unique: Bool) -> [String] {
    guard id.split(separator: ".").count >= 2, !id.hasPrefix("com.apple.") else { return [] }
    let library = base + "/Library/"
    var paths = [
      "Application Support/\(id)", "Caches/\(id)", "Caches/\(id).ShipIt", "HTTPStorages/\(id)", "HTTPStorages/\(id).binarycookies",
      "WebKit/\(id)", "Logs/\(id)", "Preferences/\(id).plist", "Saved Application State/\(id).savedState", "Containers/\(id)", "Application Scripts/\(id)",
    ]
    if unique && name.count > 2 { paths += ["Application Support/\(name)", "Logs/\(name)", "Caches/\(name)"] }
    var seen = Set<String>()
    return paths.map { library + $0 }.filter { path in
      var info = stat()
      guard lstat(path, &info) == 0, info.st_mode & S_IFMT != S_IFLNK else { return false }
      return seen.insert("\(info.st_dev):\(info.st_ino)").inserted && (try? Safety.check(path, roots: [library.dropLast().description], base: base)) != nil
    }
  }

  static func fileSize(_ path: String) -> Int64 {
    var info = stat()
    guard lstat(path, &info) == 0 else { return 0 }
    return info.st_mode & S_IFMT == S_IFDIR ? DiskScanner().scan(path).root.bytes : Int64(info.st_blocks) * 512
  }
}
