import CryptoKit
import Darwin
import Foundation

/// Large files, exact copies and old downloads, all in the user's own folders.
enum Files {
  static let large: Int64 = 500_000_000
  private static let packages = [".photoslibrary", ".app", ".musiclibrary", ".tvlibrary", ".imovielibrary", ".fcpbundle", ".utm", ".sparsebundle", ".xcarchive", ".pvm", ".vmwarevm", ".logicx", ".band", ".git", ".framework", ".xcframework", ".xcodeproj"]

  static func items(_ scan: ScanResult, base: String = home) -> [Item] {
    let own = scan.bigFiles.filter { personal($0.path, base) }
    let duplicates = duplicates(own, base)
    let copies = Set(duplicates.flatMap(\.paths))
    var items = own.filter { $0.bytes >= large && !copies.contains($0.path) }.prefix(200).map { file -> Item in
      let opened = lastOpened(file.path) ?? file.modified
      var item = make(file.path, "large", file.bytes, opened, base)
      item.effect = "It goes to the Trash. Endod doesn't know whether another app uses it, so check first."
      return item
    }
    items += duplicates
    items += downloads(scan, base, except: Set(items.flatMap(\.paths)))
    return items
  }

  /// Not in Library, not in a hidden folder, not inside an app, project dependency or media library.
  private static func personal(_ path: String, _ base: String) -> Bool {
    guard path.hasPrefix(base + "/") else { return false }
    let parts = path.dropFirst(base.count + 1).split(separator: "/")
    guard let first = parts.first, first != "Library" else { return false }
    return !parts.contains { p in p.hasPrefix(".") || ["node_modules", "Pods", "DerivedData", "venv", "target", "vendor"].contains(p) || packages.contains { p.hasSuffix($0) } }
  }

  private static func make(_ path: String, _ group: String, _ bytes: Int64, _ date: Int, _ base: String) -> Item {
    var item = Item(id: "file:" + path, section: .files, group: group, name: path.fileName, detail: path.folder.tilde, bytes: bytes, method: .trash, paths: [path], roots: [base])
    item.months = months(since: date)
    item.tag = age(months: item.months)
    return item
  }

  static func lastOpened(_ path: String) -> Int? {
    guard let item = MDItemCreate(nil, path as CFString), let date = MDItemCopyAttribute(item, kMDItemLastUsedDate) as? Date else { return nil }
    return Int(date.timeIntervalSince1970)
  }

  // MARK: - Exact copies

  static func duplicates(_ files: [BigFile], _ base: String) -> [Item] {
    var items: [Item] = []
    // Same length first, then the start and end of the file, then every byte.
    let sameLength = Dictionary(grouping: files) { $0.length }.values.filter { $0.count > 1 }
    let ends = digests(sameLength.flatMap { $0 }, full: false)
    let likely = sameLength.flatMap { Dictionary(grouping: $0) { ends[$0.path] ?? $0.path }.values.filter { $0.count > 1 } }
    let whole = digests(likely.flatMap { $0 }, full: true)
    for group in likely {
      do {
        for same in Dictionary(grouping: group, by: { whole[$0.path] ?? $0.path }).values where same.count > 1 {
          let sorted = same.sorted { ($0.modified, $0.path) < ($1.modified, $1.path) }
          let keep = sorted[0], extra = Array(sorted.dropFirst())
          var item = make(extra[0].path, "copies", extra.reduce(0) { $0 + $1.bytes }, extra[0].modified, base)
          item.paths = extra.map(\.path)
          item.detail = plural(extra.count, "extra copy", "extra copies")
          item.tag = "Same content"
          item.keeps = keep.path
          item.keepsLength = keep.length
          item.parts = [Part("Stays: " + keep.path.tilde, keep.bytes)] + extra.map { Part("Goes: " + $0.path.tilde, $0.bytes) }
          item.effect = "The oldest copy stays. Endod compared every byte, not just the names. Copies made in Finder can share disk space, so you may get back less."
          items.append(item)
        }
      }
    }
    return items.sorted { $0.bytes > $1.bytes }
  }

  private static func digests(_ files: [BigFile], full: Bool) -> [String: String] {
    var out: [String: String] = [:]
    let lock = NSLock()
    DispatchQueue.concurrentPerform(iterations: files.count) { i in
      guard let d = digest(files[i].path, full: full) else { return }
      lock.lock(); out[files[i].path] = d; lock.unlock()
    }
    return out
  }

  private static func digest(_ path: String, full: Bool) -> String? {
    let fd = open(path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC)
    guard fd >= 0 else { return nil }
    defer { close(fd) }
    _ = fcntl(fd, F_NOCACHE, 1)
    var info = stat()
    guard fstat(fd, &info) == 0 else { return nil }
    var hash = SHA256()
    let chunk = full ? 4 << 20 : 256 << 10
    let buffer = UnsafeMutableRawPointer.allocate(byteCount: chunk, alignment: 4096)
    defer { buffer.deallocate() }
    if full {
      while true {
        let n = Darwin.read(fd, buffer, chunk)
        if n < 0 { return nil }
        if n == 0 { break }
        hash.update(bufferPointer: UnsafeRawBufferPointer(start: buffer, count: n))
      }
    } else {
      for offset in [0, max(0, info.st_size - off_t(chunk))] {
        let n = pread(fd, buffer, chunk, offset)
        guard n >= 0 else { return nil }
        hash.update(bufferPointer: UnsafeRawBufferPointer(start: buffer, count: n))
      }
    }
    return hash.finalize().map { String(format: "%02x", $0) }.joined()
  }

  // MARK: - Downloads nobody touched for 90 days

  private static func downloads(_ scan: ScanResult, _ base: String, except: Set<String>) -> [Item] {
    let folder = base + "/Downloads"
    guard scan.dir(folder)?.denied == false, let names = try? FileManager.default.contentsOfDirectory(atPath: folder) else { return [] }
    let limit = Int(Date().timeIntervalSince1970) - 90 * 86400
    return names.compactMap { name -> Item? in
      let path = folder + "/" + name
      var info = stat()
      guard !name.hasPrefix("."), !except.contains(path), lstat(path, &info) == 0, info.st_mode & S_IFMT != S_IFLNK else { return nil }
      let dir = scan.dir(path)
      let bytes = dir?.bytes ?? Int64(info.st_blocks) * 512
      let opened = lastOpened(path)
      let last = max(opened ?? 0, info.st_mtimespec.tv_sec, info.st_birthtimespec.tv_sec)
      guard bytes > 1_000_000, last < limit else { return nil }
      var item = make(path, "downloads", bytes, last, base)
      item.detail = opened == nil ? "No record of opening it" : ["dmg", "pkg"].contains((name as NSString).pathExtension) ? "Installer" : "Not opened since then"
      item.parts = dir.map { $0.children.map { Part($0.name, $0.bytes) }.top(total: bytes) } ?? []
      item.effect = opened == nil ? "macOS has no record of you opening this one. Check it before you remove it." : "It goes to the Trash."
      return item
    }.sorted { $0.bytes > $1.bytes }
  }
}
