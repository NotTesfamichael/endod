import AppKit
import Darwin
import Foundation

/// Decides whether a path may be removed. Everything that deletes or moves files asks here first.
public enum Safety {
  /// Refused, together with everything inside them.
  static func secret(_ base: String) -> [String] {
    [
      ".ssh", ".gnupg", ".aws", ".kube", ".docker/config.json", ".config/gcloud", ".password-store", ".netrc",
      "Library/Keychains", "Library/Mobile Documents", "Library/CloudStorage", "Library/Messages", "Library/Mail",
      "Library/Accounts", "Library/Calendars", "Library/Photos", "Library/Safari", "Library/Cookies",
      "Library/Application Support/Endod", "Library/Application Support/AddressBook",
      "Library/Application Support/com.apple.TCC", "Library/Application Support/MobileSync",
    ].map { base + "/" + $0 }
  }

  /// The folder itself is refused, but things inside it are allowed.
  static func container(_ base: String) -> [String] {
    ([
      "", "/Desktop", "/Documents", "/Downloads", "/Movies", "/Music", "/Pictures", "/Public", "/Applications",
      "/.Trash", "/.config", "/.local", "/Library", "/Library/Caches", "/Library/Logs", "/Library/Preferences",
      "/Library/Application Support", "/Library/Containers", "/Library/Group Containers", "/Library/Developer",
      "/Library/Developer/Xcode", "/Library/Developer/CoreSimulator", "/Library/LaunchAgents", "/Library/HTTPStorages", "/Library/WebKit", "/Library/Saved Application State",
      "/Library/Preferences/ByHost", "/Library/Application Scripts", "/.local/share",
    ].map { base + $0 }) + [
      "/", "/Applications", "/Applications/Utilities", "/Library", "/Library/LaunchAgents",
      "/Library/LaunchDaemons", "/Library/Application Support", "/Library/Caches", "/Library/Logs", "/Library/Preferences", "/Library/PrivilegedHelperTools", "/Users", "/System", "/usr", "/bin", "/sbin",
      "/private", "/private/var", "/private/etc", "/etc", "/var", "/opt", "/opt/homebrew", "/usr/local", "/Volumes",
    ]
  }

  static let system = ["/System", "/usr/bin", "/usr/lib", "/usr/libexec", "/usr/sbin", "/usr/share", "/bin", "/sbin", "/private/etc"]

  static func inside(_ path: String, _ folder: String) -> Bool {
    path == folder || path.hasPrefix(folder == "/" ? "/" : folder + "/")
  }

  /// Throws unless the path is inside an approved folder, has no links on the way, and isn't protected.
  /// With `contents`, the folder itself stays and only what is inside it goes.
  public static func check(_ path: String, roots: [String], contents: Bool = false, base: String = home) throws {
    let parts = path.split(separator: "/", omittingEmptySubsequences: false).dropFirst()
    guard path.hasPrefix("/"), !path.contains("\0"), !parts.contains(where: { $0 == "." || $0 == ".." || $0 == "" })
    else { throw Problem("\(path.tilde) isn't a complete path.") }
    guard roots.contains(where: { inside(path, $0) }) else {
      throw Problem("\(path.tilde) is outside the folder Endod expected.")
    }
    // Compare without case too, because the disk usually ignores case.
    let lower = path.lowercased()
    for folder in secret(base).map({ $0.lowercased() }) where inside(lower, folder) || inside(folder, lower) {
      throw Problem("\(path.tilde) is protected. Endod never removes it.")
    }
    if system.contains(where: { inside(lower, $0.lowercased()) }) {
      throw Problem("\(path.tilde) belongs to macOS.")
    }
    if !contents, container(base).contains(where: { $0.lowercased() == lower }) {
      throw Problem("\(path.tilde) is a main folder. Endod never removes it.")
    }
    var info = stat()
    guard lstat(path, &info) == 0 else {
      throw Problem(errno == ENOENT ? "\(path.tilde) is already gone." : "macOS won't let Endod read \(path.tilde).")
    }
    if info.st_mode & S_IFMT == S_IFLNK, contents { throw Problem("\(path.tilde) is a link. Endod doesn't follow links.") }
    let parent = path.folder
    guard let real = realpath(parent, nil) else { throw Problem("macOS won't let Endod read \(parent.tilde).") }
    defer { free(real) }
    guard String(cString: real) == parent else {
      throw Problem("\(path.tilde) goes through a link. Endod doesn't follow links.")
    }
  }

  // MARK: - In use

  public static func running(_ bundleIDs: [String]) -> String? {
    for id in bundleIDs {
      if let app = NSRunningApplication.runningApplications(withBundleIdentifier: id).first(where: { !$0.isTerminated }) {
        return app.localizedName ?? id
      }
    }
    return nil
  }

  /// The name of a program that has a file open inside one of these folders.
  public static func openBy(_ folders: [String]) -> String? {
    let prefixes = folders.map { $0 + "/" }
    var pids = [pid_t](repeating: 0, count: 8192)
    let n = Int(proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size)))
    guard n > 0 else { return nil }
    let me = getpid()
    let pathOffset = MemoryLayout<proc_fileinfo>.size + MemoryLayout<vnode_info>.size
    var info = vnode_fdinfowithpath()
    for pid in pids.prefix(n) where pid > 0 && pid != me {
      let needed = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, nil, 0)
      guard needed > 0 else { continue }
      var fds = [proc_fdinfo](repeating: proc_fdinfo(), count: Int(needed) / MemoryLayout<proc_fdinfo>.stride + 16)
      let got = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, &fds, Int32(fds.count * MemoryLayout<proc_fdinfo>.stride))
      guard got > 0 else { continue }
      for fd in fds.prefix(Int(got) / MemoryLayout<proc_fdinfo>.stride) where fd.proc_fdtype == UInt32(PROX_FDTYPE_VNODE) {
        guard proc_pidfdinfo(pid, fd.proc_fd, PROC_PIDFDVNODEPATHINFO, &info, Int32(MemoryLayout<vnode_fdinfowithpath>.size)) > 0
        else { continue }
        let open = withUnsafeBytes(of: &info) { String(cString: $0.baseAddress!.advanced(by: pathOffset).assumingMemoryBound(to: CChar.self)) }
        if prefixes.contains(where: open.hasPrefix) {
          var name = [CChar](repeating: 0, count: 256)
          proc_name(pid, &name, 256)
          let text = String(cString: name)
          return text.isEmpty ? "Another program" : text
        }
      }
    }
    return nil
  }
}

/// Deletes folders through open handles, so a folder swapped for a link halfway through is never followed.
enum Remover {
  struct Outcome { var bytes: Int64 = 0; var files = 0; var failed = 0; var firstError = "" }

  /// Deletes everything inside a folder and keeps the folder. `keep` can spare a file.
  static func empty(_ path: String, keep: ((stat) -> Bool)? = nil, live: (Int64) -> Void = { _ in }) throws -> Outcome {
    let fd = open(path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
    guard fd >= 0 else { throw Problem("macOS won't let Endod open \(path.tilde): \(String(cString: strerror(errno))).") }
    defer { close(fd) }
    var info = stat()
    fstat(fd, &info)
    var out = Outcome()
    clear(fd, device: info.st_dev, keep: keep, live: live, &out)
    return out
  }

  private static func clear(_ fd: Int32, device: dev_t, keep: ((stat) -> Bool)?, live: (Int64) -> Void, _ out: inout Outcome) {
    let copy = openat(fd, ".", O_RDONLY | O_DIRECTORY | O_CLOEXEC)
    guard copy >= 0, let dir = fdopendir(copy) else { fail(&out); return }
    var names: [String] = []
    while let entry = readdir(dir) {
      let name = withUnsafePointer(to: &entry.pointee.d_name) {
        $0.withMemoryRebound(to: CChar.self, capacity: 1024) { String(cString: $0) }
      }
      if name != "." && name != ".." { names.append(name) }
    }
    closedir(dir)
    for name in names {
      var info = stat()
      guard fstatat(fd, name, &info, AT_SYMLINK_NOFOLLOW) == 0, info.st_dev == device else { continue }
      if info.st_mode & S_IFMT == S_IFDIR {
        let child = openat(fd, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard child >= 0 else { fail(&out); continue }
        // Some tools store folders as read-only. They belong to this user, so allow deleting inside.
        if info.st_mode & S_IWUSR == 0 { fchmod(child, info.st_mode & 0o7777 | S_IRWXU) }
        clear(child, device: device, keep: keep, live: live, &out)
        close(child)
        if unlinkat(fd, name, AT_REMOVEDIR) != 0, keep == nil, errno != ENOENT { fail(&out) }
      } else {
        if let keep, keep(info) { continue }
        if unlinkat(fd, name, 0) == 0 {
          out.files += 1
          if info.st_nlink <= 1 { out.bytes += Int64(info.st_blocks) * 512 }
          if out.files % 400 == 0 { live(out.bytes) }
        } else if errno != ENOENT { fail(&out) }
      }
    }
  }

  private static func fail(_ out: inout Outcome) {
    if out.failed == 0 { out.firstError = String(cString: strerror(errno)) }
    out.failed += 1
  }

  /// Deletes one file or folder, and everything inside it, through open handles. Links are deleted, never followed.
  static func erase(_ path: String) throws -> Outcome {
    let parent = open(path.folder, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
    guard parent >= 0 else { throw Problem("macOS won't let Endod open \(path.folder.tilde): \(String(cString: strerror(errno))).") }
    defer { close(parent) }
    let name = path.fileName
    var info = stat(), out = Outcome()
    guard fstatat(parent, name, &info, AT_SYMLINK_NOFOLLOW) == 0 else { throw Problem("\(path.tilde) is already gone.") }
    if info.st_mode & S_IFMT == S_IFDIR {
      let child = openat(parent, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
      guard child >= 0 else { throw Problem("macOS won't let Endod open \(path.tilde): \(String(cString: strerror(errno))).") }
      if info.st_mode & S_IWUSR == 0 { fchmod(child, info.st_mode & 0o7777 | S_IRWXU) }
      clear(child, device: info.st_dev, keep: nil, live: { _ in }, &out)
      close(child)
      if unlinkat(parent, name, AT_REMOVEDIR) != 0, errno != ENOENT { fail(&out) }
    } else if unlinkat(parent, name, 0) == 0 {
      out.files += 1
      if info.st_nlink <= 1 { out.bytes += Int64(info.st_blocks) * 512 }
    } else if errno != ENOENT { fail(&out) }
    return out
  }

  /// Moves one item to the Trash and returns where it went.
  static func trash(_ path: String) throws -> String {
    var result: NSURL?
    try FileManager.default.trashItem(at: URL(fileURLWithPath: path), resultingItemURL: &result)
    guard let new = result?.path else { throw Problem("macOS moved \(path.tilde) but didn't say where.") }
    return new
  }
}
