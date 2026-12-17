import Foundation

public struct SavedValue: Codable, Sendable { let domain: String, key: String; let old: Data? }
public struct Moved: Codable, Sendable { public let from: String, to: String; public let asAdmin: Bool }

/// Everything Endod changed, newest first, kept in one small file.
public final class History: @unchecked Sendable {
  public enum Kind: String, Codable, Sendable { case cleaned, trashed, tweak, startup, models, security }
  public struct Entry: Codable, Identifiable, Sendable {
    public var id = UUID().uuidString
    public var date = Date()
    public var kind: Kind
    public var title: String
    public var detail: String
    public var bytes: Int64 = 0
    /// The tweak or startup item this belongs to.
    public var subject: String?
    public var commands: [String] = []
    public var moved: [Moved] = []
    var settings: [SavedValue] = []
    public var undone = false

    public init(kind: Kind, title: String, detail: String, bytes: Int64 = 0, subject: String? = nil, commands: [String] = [], moved: [Moved] = []) {
      self.kind = kind; self.title = title; self.detail = detail; self.bytes = bytes
      self.subject = subject; self.commands = commands; self.moved = moved
    }

    public var canUndo: Bool { !undone && (kind == .tweak || kind == .startup || !moved.isEmpty) }
  }

  public static let shared = History(home + "/Library/Application Support/Endod/history.json")
  private let path: String
  private let lock = NSLock()

  public init(_ path: String) { self.path = path }

  public func entries() -> [Entry] { lock.lock(); defer { lock.unlock() }; return (try? load()) ?? [] }

  private func load() throws -> [Entry] {
    guard FileManager.default.fileExists(atPath: path) else { return [] }
    return try JSONDecoder().decode([Entry].self, from: Data(contentsOf: URL(fileURLWithPath: path)))
  }
  private func edit(_ body: (inout [Entry]) -> Void) throws {
    lock.lock(); defer { lock.unlock() }
    var list: [Entry]
    do { list = try load() } catch { throw Problem("Endod can't read its history, so it won't change anything. The file is \(path.tilde).") }
    body(&list)
    try FileManager.default.createDirectory(atPath: path.folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    try JSONEncoder().encode(Array(list.prefix(1000))).write(to: URL(fileURLWithPath: path), options: .atomic)
  }
  public func add(_ entry: Entry) throws { try edit { $0.insert(entry, at: 0) } }
  public func remove(_ id: String) throws { try edit { $0.removeAll { $0.id == id } } }
  public func markUndone(_ id: String) throws { try edit { l in if let i = l.firstIndex(where: { $0.id == id }) { l[i].undone = true } } }
  func latest(_ subject: String) -> Entry? { entries().first { $0.subject == subject && !$0.undone } }
  /// Checks that a record can be written before anything is removed.
  func ready() throws { try edit { _ in } }

  /// Puts trashed items back where they were. Never overwrites.
  public func putBack(_ entry: Entry) throws {
    var problems: [String] = []
    for item in entry.moved {
      let files = FileManager.default
      if files.fileExists(atPath: item.from) { problems.append("\(item.from.tilde) exists again, so it wasn't replaced."); continue }
      guard files.fileExists(atPath: item.to) else { problems.append("\(item.from.fileName) is no longer in the Trash."); continue }
      if item.asAdmin {
        let r = Shell.admin([["/bin/mv", "-n", item.to, item.from]], reason: "Endod wants to put back \(item.from.fileName).")
        if !r.ok { problems.append(r.output) }
      } else {
        do {
          try files.createDirectory(atPath: item.from.folder, withIntermediateDirectories: true)
          try files.moveItem(atPath: item.to, toPath: item.from)
        } catch { problems.append(error.localizedDescription) }
      }
    }
    if !problems.isEmpty { throw Problem(problems.joined(separator: " ")) }
    try markUndone(entry.id)
  }
}
