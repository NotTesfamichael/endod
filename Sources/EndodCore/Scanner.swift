import Darwin
import Foundation

/// One folder in the scan. Files are added up into their folder; only large files keep their own entry.
public final class Dir {
  public internal(set) var name: String
  public internal(set) unowned(unsafe) var parent: Dir?
  public internal(set) var children: [Dir] = []
  /// Size on disk of everything inside, after the scan has finished.
  public internal(set) var bytes: Int64 = 0
  public internal(set) var files: Int = 0
  /// The newest change to a file directly in this folder, in seconds since 1970.
  public internal(set) var newest: Int = 0
  /// Names of marker files found here, such as package.json.
  public internal(set) var markers: Markers = []
  public internal(set) var denied = false

  init(name: String, parent: Dir?) {
    self.name = name
    self.parent = parent
  }

  public var path: String {
    var parts: [String] = []
    var node: Dir? = self
    while let n = node { parts.append(n.name); node = n.parent }
    let joined = parts.reversed().joined(separator: "/")
    return joined.hasPrefix("//") ? String(joined.dropFirst()) : joined
  }

  public func child(_ name: String) -> Dir? { children.first { $0.name == name } }
}

public struct Markers: OptionSet, Sendable {
  public let rawValue: UInt16
  public init(rawValue: UInt16) { self.rawValue = rawValue }
  public static let packageJSON = Markers(rawValue: 1)
  public static let npm = Markers(rawValue: 2)
  public static let pnpm = Markers(rawValue: 4)
  public static let yarn = Markers(rawValue: 8)
  public static let bun = Markers(rawValue: 16)
  /// node_modules here is a link to another place.
  public static let linkedModules = Markers(rawValue: 32)

  static func of(_ name: UnsafePointer<CChar>, _ length: Int) -> Markers {
    // Checked for every file, so compare lengths before anything else.
    switch length {
    case 12: return strcmp(name, "package.json") == 0 ? .packageJSON : []
    case 17: return strcmp(name, "package-lock.json") == 0 ? .npm : []
    case 14: return strcmp(name, "pnpm-lock.yaml") == 0 ? .pnpm : []
    case 9: return strcmp(name, "yarn.lock") == 0 ? .yarn : strcmp(name, "bun.lockb") == 0 ? .bun : []
    case 8: return strcmp(name, "bun.lock") == 0 ? .bun : []
    default: return []
    }
  }
}

public struct BigFile: Sendable {
  public let path: String
  /// Size on disk.
  public let bytes: Int64
  public let length: Int64
  public let modified: Int
  public let inode: UInt64
}

public struct ScanResult {
  public let root: Dir
  public let bigFiles: [BigFile]
  public let items: Int
  public let seconds: Double
  public let denied: Int
  public let complete: Bool

  /// Finds a scanned folder by its full path.
  public func dir(_ path: String) -> Dir? {
    let base = root.name
    if path == base { return root }
    let prefix = base == "/" ? "/" : base + "/"
    guard path.hasPrefix(prefix) else { return nil }
    var node = root
    for part in path.dropFirst(prefix.count).split(separator: "/") {
      guard let next = node.child(String(part)) else { return nil }
      node = next
    }
    return node
  }
}

/// Reads a whole folder tree in one pass. Each folder is read in bulk with getattrlistbulk,
/// and several threads share the folders that are still waiting.
public final class DiskScanner {
  public struct Options {
    /// Files at least this big keep their own entry.
    public var bigFile: Int64 = 50_000_000
    public var skip: Set<String> = []
    public var threads = max(4, min(16, ProcessInfo.processInfo.activeProcessorCount))
    public init() {}
  }

  private let options: Options
  private let lock = NSCondition()
  private var waiting: [Dir] = []
  private var busy = 0
  private var idle = 0
  private var stopped = false
  private var linked = Set<UInt64>()
  private let linkLock = NSLock()
  private var big: [BigFile] = []
  private var itemCount = 0
  private var byteCount: Int64 = 0
  private var deniedCount = 0
  private var current = ""

  public init(_ options: Options = Options()) { self.options = options }

  public func stop() {
    lock.lock(); stopped = true; lock.broadcast(); lock.unlock()
  }

  /// What has been read so far. Safe to call from any thread.
  public func progress() -> (items: Int, bytes: Int64, path: String) {
    lock.lock(); defer { lock.unlock() }
    return (itemCount, byteCount, current)
  }

  public func scan(_ path: String) -> ScanResult {
    let start = DispatchTime.now().uptimeNanoseconds
    DiskScanner.neverDownloadCloudFiles()
    let root = Dir(name: path, parent: nil)
    waiting = [root]
    busy = 0
    let group = DispatchGroup()
    for _ in 0..<options.threads {
      group.enter()
      let thread = Thread { [self] in work(); group.leave() }
      thread.stackSize = 1 << 20
      thread.qualityOfService = .userInitiated
      thread.start()
    }
    group.wait()
    DiskScanner.total(root)
    let seconds = Double(DispatchTime.now().uptimeNanoseconds - start) / 1e9
    return ScanResult(
      root: root, bigFiles: big.sorted { $0.bytes > $1.bytes }, items: itemCount, seconds: seconds,
      denied: deniedCount, complete: !stopped)
  }

  /// Reads one folder without going into the folders inside it.
  static func one(_ path: String) -> Dir? {
    let dir = Dir(name: path, parent: nil), buffer = UnsafeMutableRawPointer.allocate(byteCount: bufferSize, alignment: 16)
    defer { buffer.deallocate() }
    var local: [Dir] = [], found: [BigFile] = [], items = 0, denied = 0, bytes: Int64 = 0
    DiskScanner().read(dir, buffer, &local, &found, &items, &bytes, &denied)
    return dir.denied ? nil : dir
  }

  /// Makes this process fail instead of downloading a file that only exists in the cloud.
  static func neverDownloadCloudFiles() {
    setiopolicy_np(
      Int32(IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES), Int32(IOPOL_SCOPE_PROCESS),
      Int32(IOPOL_MATERIALIZE_DATALESS_FILES_OFF))
  }

  // MARK: - Threads

  private func work() {
    let buffer = UnsafeMutableRawPointer.allocate(byteCount: DiskScanner.bufferSize, alignment: 16)
    defer { buffer.deallocate() }
    var local: [Dir] = []
    var found: [BigFile] = []
    var items = 0, bytes: Int64 = 0, denied = 0
    while true {
      if local.isEmpty {
        lock.lock()
        itemCount += items; byteCount += bytes; deniedCount += denied
        items = 0; bytes = 0; denied = 0
        idle += 1
        while waiting.isEmpty && busy > 0 && !stopped { lock.wait() }
        idle -= 1
        if stopped || waiting.isEmpty {
          big += found
          lock.broadcast(); lock.unlock()
          return
        }
        let take = max(1, min(32, waiting.count / options.threads))
        local.append(contentsOf: waiting.suffix(take))
        waiting.removeLast(take)
        busy += 1
        current = local[local.count - 1].path
        lock.unlock()
      }
      var sinceShare = 0
      while let dir = local.popLast() {
        if stopped { local.removeAll(); break }
        read(dir, buffer, &local, &found, &items, &bytes, &denied)
        sinceShare += 1
        // Give half away when another thread has nothing to do.
        if local.count > 1 && (idle > 0 || sinceShare > 256) {
          lock.lock()
          if idle > 0 {
            let give = local.count / 2
            waiting.append(contentsOf: local.prefix(give))
            local.removeFirst(give)
            lock.broadcast()
          }
          itemCount += items; byteCount += bytes
          items = 0; bytes = 0; sinceShare = 0
          current = dir.path
          lock.unlock()
        }
      }
      lock.lock(); busy -= 1; if busy == 0 { lock.broadcast() }; lock.unlock()
    }
  }

  // MARK: - Reading one folder

  private static let bufferSize = 256 * 1024
  private static let regular: UInt32 = 1, directory: UInt32 = 2, link: UInt32 = 5
  private static let dataless: UInt32 = 0x4000_0000

  private static let request: attrlist = {
    var list = attrlist()
    list.bitmapcount = UInt16(ATTR_BIT_MAP_COUNT)
    list.commonattr =
      attrgroup_t(ATTR_CMN_RETURNED_ATTRS) | attrgroup_t(ATTR_CMN_NAME) | attrgroup_t(ATTR_CMN_OBJTYPE)
      | attrgroup_t(ATTR_CMN_MODTIME) | attrgroup_t(ATTR_CMN_FLAGS) | attrgroup_t(ATTR_CMN_FILEID)
      | attrgroup_t(ATTR_CMN_ERROR)
    list.dirattr = attrgroup_t(ATTR_DIR_MOUNTSTATUS)
    list.fileattr =
      attrgroup_t(ATTR_FILE_LINKCOUNT) | attrgroup_t(ATTR_FILE_ALLOCSIZE) | attrgroup_t(ATTR_FILE_DATALENGTH)
    return list
  }()

  private func read(
    _ dir: Dir, _ buffer: UnsafeMutableRawPointer, _ local: inout [Dir], _ found: inout [BigFile],
    _ items: inout Int, _ total: inout Int64, _ denied: inout Int
  ) {
    let path = dir.path
    let fd = open(path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK)
    guard fd >= 0 else {
      if errno == EPERM || errno == EACCES { dir.denied = true; denied += 1 }
      return
    }
    defer { close(fd) }
    var list = DiskScanner.request
    var sum: Int64 = 0
    while true {
      let count = getattrlistbulk(fd, &list, buffer, DiskScanner.bufferSize, UInt64(FSOPT_NOFOLLOW))
      if count <= 0 { break }
      var entry = UnsafeRawPointer(buffer)
      for _ in 0..<count {
        let length = Int(entry.loadUnaligned(as: UInt32.self))
        defer { entry += length }
        var field = entry + 4
        let common = field.loadUnaligned(as: UInt32.self)
        let dirs = (field + 8).loadUnaligned(as: UInt32.self)
        let files = (field + 12).loadUnaligned(as: UInt32.self)
        field += 20
        if common & UInt32(bitPattern: ATTR_CMN_ERROR.asInt32) != 0 {
          let error = field.loadUnaligned(as: UInt32.self)
          field += 4
          if error != 0 { continue }
        }
        guard common & 1 != 0 else { continue }
        let name = (field + Int(field.loadUnaligned(as: Int32.self))).assumingMemoryBound(to: CChar.self)
        let nameLength = Int((field + 4).loadUnaligned(as: UInt32.self)) - 1
        field += 8
        var type: UInt32 = 0, modified = 0, flags: UInt32 = 0, inode: UInt64 = 0
        if common & 0x8 != 0 { type = field.loadUnaligned(as: UInt32.self); field += 4 }
        if common & 0x400 != 0 { modified = field.loadUnaligned(as: Int.self); field += 16 }
        if common & 0x40000 != 0 { flags = field.loadUnaligned(as: UInt32.self); field += 4 }
        if common & 0x200_0000 != 0 { inode = field.loadUnaligned(as: UInt64.self); field += 8 }
        items += 1
        if type == DiskScanner.directory {
          if dirs & 0x4 != 0, field.loadUnaligned(as: UInt32.self) & 1 != 0 { continue }
          if flags & DiskScanner.dataless != 0 { continue }
          let text = String(cString: name)
          if !options.skip.isEmpty, options.skip.contains(path + "/" + text) { continue }
          let child = Dir(name: text, parent: dir)
          dir.children.append(child)
          local.append(child)
          continue
        }
        var links: UInt32 = 1, size: Int64 = 0, data: Int64 = 0
        if files & 0x1 != 0 { links = field.loadUnaligned(as: UInt32.self); field += 4 }
        if files & 0x4 != 0 { size = field.loadUnaligned(as: Int64.self); field += 8 }
        if files & 0x200 != 0 { data = field.loadUnaligned(as: Int64.self) }
        if type == DiskScanner.link {
          if nameLength == 12, strcmp(name, "node_modules") == 0 { dir.markers.insert(.linkedModules) }
        }
        // A file with several names is counted once.
        if links > 1 {
          linkLock.lock()
          let first = linked.insert(inode).inserted
          linkLock.unlock()
          if !first { continue }
        }
        sum += size
        dir.files += 1
        if modified > dir.newest { dir.newest = modified }
        dir.markers.formUnion(Markers.of(name, nameLength))
        if size >= options.bigFile, type == DiskScanner.regular {
          found.append(
            BigFile(
              path: (path == "/" ? "" : path) + "/" + String(cString: name), bytes: size, length: data,
              modified: modified, inode: inode))
        }
      }
    }
    dir.bytes = sum
    total += sum
  }

  /// Adds folder sizes up, from the deepest folder to the top.
  private static func total(_ root: Dir) {
    var order = [root]
    var i = 0
    while i < order.count { order.append(contentsOf: order[i].children); i += 1 }
    for dir in order.reversed() {
      guard let parent = dir.parent else { continue }
      parent.bytes += dir.bytes
      parent.files += dir.files
    }
  }
}

extension UInt32 { fileprivate var asInt32: Int32 { Int32(bitPattern: self) } }
extension Int32 { fileprivate var asInt32: Int32 { self } }
