import Foundation

/// What one scan found. The app and the command both read from this.
public struct Findings {
  public let scan: ScanResult
  public var items: [Item]
  public internal(set) var groups: [Startup.Group]
  public let fullAccess: Bool
  /// Pages whose work isn't finished yet.
  public internal(set) var pending: Set<Section>

  public func items(_ section: Section) -> [Item] { items.filter { $0.section == section } }
  public func item(_ id: String) -> Item? { items.first { $0.id == id } }
}

public final class Engine {
  private let lock = NSLock()
  private var scanner: DiskScanner?
  public let base: String
  public init(base: String = home) { self.base = base }

  /// True when the user turned on Full Disk Access. Found out by opening a file that needs it.
  public static var fullAccess: Bool {
    let fd = open("/Library/Application Support/com.apple.TCC/TCC.db", O_RDONLY)
    if fd >= 0 { close(fd); return true }
    return false
  }

  public func stop() { lock.lock(); scanner?.stop(); lock.unlock() }
  public func progress() -> (items: Int, bytes: Int64, path: String) {
    lock.lock(); defer { lock.unlock() }
    return scanner?.progress() ?? (0, 0, "")
  }

  /// Scans once. `part` receives the findings again each time a page is ready, from any thread.
  public func scan(part: ((Findings) -> Void)? = nil) -> Findings? {
    var options = DiskScanner.Options()
    let full = Engine.fullAccess
    // Cloud folders belong to other services. Without Full Disk Access, reading other apps'
    // private folders would only make macOS ask about each one.
    options.skip = Set(["Library/CloudStorage", "Library/Mobile Documents"].map { base + "/" + $0 })
    if !full { options.skip.formUnion(["Library/Containers", "Library/Group Containers"].map { base + "/" + $0 }) }
    let scanner = DiskScanner(options)
    lock.lock(); self.scanner = scanner; lock.unlock()
    let result = scanner.scan(base)
    guard result.complete else { return nil }
    var found = Findings(scan: result, items: [], groups: [], fullAccess: full, pending: [.caches, .projects, .files, .apps, .leftovers])
    let gather = NSLock()
    func put(_ section: Section, _ list: [Item], _ groups: [Startup.Group]? = nil) {
      gather.lock(); defer { gather.unlock() }
      found.items += list
      found.pending.remove(section)
      if let groups { found.groups = groups }
      part?(found)
    }
    // Each page appears as soon as its own work is done. Comparing copies byte by byte takes longest.
    let work: [(String, () -> Void)] = [
      ("caches", { put(.caches, Caches.items(result, base: self.base)) }),
      ("projects", { put(.projects, Projects.items(result, base: self.base)) }),
      ("startup", { let jobs = Startup.jobs(); put(.leftovers, Startup.leftovers(jobs), Startup.groups(jobs)) }),
      ("apps", { put(.apps, Apps.items(result, base: self.base)) }),
      ("files", { put(.files, Files.items(result, base: self.base)) }),
    ]
    let trace = ProcessInfo.processInfo.environment["ENDOD_TIMES"] != nil
    let start = Date()
    DispatchQueue.concurrentPerform(iterations: work.count) { i in
      work[i].1()
      if trace { print(work[i].0, String(format: "%.2f s", Date().timeIntervalSince(start))) }
    }
    return found
  }

  // MARK: - Disk map

  /// The contents of one scanned folder. Folders can be opened; some things can be selected.
  public static func map(_ findings: Findings, _ path: String) -> (folders: [Dir], items: [Item]) {
    guard let dir = findings.scan.dir(path) else { return ([], []) }
    var items: [Item] = []
    var small: (Int, Int64) = (0, 0)
    for name in (try? FileManager.default.contentsOfDirectory(atPath: path)) ?? [] {
      let full = path + "/" + name
      var info = stat()
      guard lstat(full, &info) == 0, info.st_mode & S_IFMT == S_IFREG else { continue }
      let bytes = Int64(info.st_blocks) * 512
      if bytes < 1_000_000 { small.0 += 1; small.1 += bytes; continue }
      items.append(mapItem(full, bytes))
    }
    if small.1 > 1_000_000 {
      var item = Item(id: "small:" + path, section: .map, name: plural(small.0, "file") + " under 1 MB", bytes: small.1, method: .trash, paths: [], roots: [])
      item.locked = "Too small to list"
      item.lockReason = "Open this folder in Finder to see each one."
      items.append(item)
    }
    return (dir.children.filter { $0.bytes > 0 }.sorted { $0.bytes > $1.bytes }, items.sorted { $0.bytes > $1.bytes })
  }

  /// A file or folder picked in the map, with the reason when it can't be removed there.
  public static func mapItem(_ path: String, _ bytes: Int64) -> Item {
    var item = Item(id: "map:" + path, section: .map, name: path.fileName, detail: path.folder.tilde, bytes: bytes, method: .trash, paths: [path], roots: [home], effect: "Everything in it goes to the Trash.")
    let parts = path.dropFirst(home.count + 1).split(separator: "/")
    if [".colima", ".lima", ".docker", ".orbstack"].contains(parts.first.map(String.init) ?? "") {
      item.locked = "Virtual machine"
      item.lockReason = "This is the disk of your virtual machines or containers. Use the tool's own delete or prune command, so nothing breaks."
    } else if parts.first == "Library" || parts.first?.hasPrefix(".") == true {
      item.locked = "Used by apps"
      item.lockReason = "Apps and tools keep their data here. Removing it by hand can break them. Use the Caches or Apps page instead."
    } else {
      do { try Safety.check(path, roots: [home]) } catch { item.locked = "Protected"; item.lockReason = error.localizedDescription }
    }
    return item
  }
}

/// Choices that the app, the command and Autopilot share.
public struct Settings: Codable, Equatable, Sendable {
  public var dryRun = true
  /// Cache rules Autopilot may clean. Empty until the user chooses.
  public var chosen: [String] = []
  public var sweepDay = 1
  public var sweepHour = 10
  public var lowLimit = 20
  public var lastWarning = Date.distantPast
  public var aiOff: Set<String> = []
  public var profileTweaks: Set<String> = []
  public init() {}

  static let path = home + "/Library/Application Support/Endod/settings.json"
  public static func load() -> Settings {
    FileManager.default.contents(atPath: path).flatMap { try? JSONDecoder().decode(Settings.self, from: $0) } ?? Settings()
  }
  public func save() {
    try? FileManager.default.createDirectory(atPath: Settings.path.folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    try? JSONEncoder().encode(self).write(to: URL(fileURLWithPath: Settings.path), options: .atomic)
  }
}
