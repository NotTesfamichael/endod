import Foundation

public enum Section: String, Codable, CaseIterable, Sendable {
  case caches, projects, files, map, apps, leftovers
}

/// How an item is removed.
public enum Method: Equatable, Sendable {
  /// Deletes what is inside the item's folders. For files that rebuild themselves.
  case delete
  /// Moves the item's paths to the Trash.
  case trash
  /// Runs a tool's own clean command, then measures what is left.
  case tool(String, [String])
  /// Deletes local Time Machine snapshots.
  case snapshots
  /// Deletes what is in the Trash.
  case emptyTrash
  /// Deletes log files older than a week.
  case oldLogs

  public var permanent: Bool { self != .trash }
}

public struct Part: Equatable, Sendable {
  public let name: String
  public let bytes: Int64
  public init(_ name: String, _ bytes: Int64) { self.name = name; self.bytes = bytes }
}

/// One thing Endod can remove, or a thing it shows and explains why it can't.
public struct Item: Identifiable, Sendable {
  public let id: String
  public var section: Section
  public var group: String
  public var name: String
  public var detail: String
  public var bytes: Int64
  public var method: Method
  public var paths: [String]
  /// Every path must sit inside one of these folders.
  public var roots: [String]
  public var tag = ""
  public var caution = false
  /// Selected when the scan finishes. Only for caches that rebuild without a cost.
  public var recommended = false
  public var parts: [Part] = []
  public var effect = ""
  /// Set when the item can't be selected: a short label and the reason.
  public var locked: String?
  public var lockReason = ""
  /// Apps that must be closed first, by bundle identifier.
  public var apps: [String] = []
  public var months = 0
  public var manager: PackageManager?
  public var project: String?
  public var needsPassword = false
  /// For exact copies: the file that stays. Nothing goes when this one is missing.
  public var keeps: String?
  public var keepsLength: Int64 = 0
  /// Every file of an app, including the ones that aren't selected. Empty for other items.
  public var pieces: [Piece] = []
  /// Things to know before or after removing it.
  public var notes: [String] = []

  public init(
    id: String, section: Section, group: String = "", name: String, detail: String = "", bytes: Int64,
    method: Method, paths: [String], roots: [String], effect: String = ""
  ) {
    self.id = id
    self.section = section
    self.group = group
    self.name = name
    self.detail = detail
    self.bytes = bytes
    self.method = method
    self.paths = paths
    self.roots = roots
    self.effect = effect
  }

  public var selectable: Bool { locked == nil && bytes > 0 }

  /// What Endod runs, in words a developer can check.
  public var command: [String] {
    switch method {
    case .tool(let tool, let arguments): return [([tool] + arguments).joined(separator: " ")]
    case .delete: return paths.map { "Delete the contents of " + $0.tilde }
    case .trash: return paths.map { "Move to Trash: " + $0.tilde }
    case .snapshots: return ["tmutil deletelocalsnapshots /"]
    case .emptyTrash: return ["Delete the contents of ~/.Trash"]
    case .oldLogs: return ["Delete files older than 7 days in ~/Library/Logs"]
    }
  }
}

public enum PackageManager: String, Sendable {
  case npm, pnpm, yarn, bun
  public var lockfile: String {
    switch self {
    case .npm: "package-lock.json"
    case .pnpm: "pnpm-lock.yaml"
    case .yarn: "yarn.lock"
    case .bun: "bun.lock"
    }
  }
  public var install: String {
    switch self {
    case .npm: "npm ci"
    case .pnpm: "pnpm install --frozen-lockfile"
    case .yarn: "yarn install --immutable"
    case .bun: "bun install --frozen-lockfile"
    }
  }
}

public let home = FileManager.default.homeDirectoryForCurrentUser.path

extension String {
  /// The path with the home folder written as ~.
  public var tilde: String {
    self == home ? "~" : hasPrefix(home + "/") ? "~" + dropFirst(home.count) : self
  }
  public var fileName: String { (self as NSString).lastPathComponent }
  public var folder: String { (self as NSString).deletingLastPathComponent }
  var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

/// Sizes the way Finder shows them: 1 GB is 1,000,000,000 bytes.
public func size(_ bytes: Int64) -> String {
  let n = Double(max(0, bytes))
  if n == 0 { return "0" }
  if n >= 99.95e9 { return String(format: "%.0f GB", n / 1e9) }
  if n >= 0.9995e9 { return String(format: "%.1f GB", n / 1e9) }
  if n >= 9.5e6 { return String(format: "%.0f MB", n / 1e6) }
  if n >= 0.95e6 { return String(format: "%.1f MB", n / 1e6) }
  return String(format: "%.0f KB", max(1, n / 1e3))
}

public func plural(_ n: Int, _ one: String, _ many: String? = nil) -> String {
  "\(n.formatted()) \(n == 1 ? one : many ?? one + "s")"
}

/// Whole months since a date, and the same in words.
func months(since seconds: Int) -> Int {
  guard seconds > 0 else { return 0 }
  return max(0, Int((Date().timeIntervalSince1970 - Double(seconds)) / (30.44 * 86400)))
}

public func age(months: Int, recent: String = "This month") -> String {
  months < 1 ? recent : months < 24 ? plural(months, "month") + " ago" : "\(months / 12) years ago"
}
