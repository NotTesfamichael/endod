import Foundation

/// Finds node_modules folders beside a package.json.
enum Projects {
  private static let generated: Set<String> = ["node_modules", ".git", ".next", "dist", "build", ".turbo", ".expo", "coverage", ".cache"]

  static func items(_ scan: ScanResult, base: String = home) -> [Item] {
    var found: [Item] = []
    func visit(_ dir: Dir, _ markers: Markers, _ private_: Bool) {
      // A workspace keeps its lockfile in a folder above.
      let own = dir.markers.intersection([.npm, .pnpm, .yarn, .bun])
      let locks = own.isEmpty ? markers : own
      if dir.markers.contains(.linkedModules), !private_, dir.markers.contains(.packageJSON) {
        var item = make(dir, dir.path + "/node_modules", nil, locks)
        lock(&item, "Linked folder", "This node_modules is a link to another place. Endod doesn't follow links.")
        found.append(item)
      }
      for child in dir.children {
        if child.name == "node_modules" {
          guard dir.markers.contains(.packageJSON) || private_ else { continue }
          guard child.bytes > 1_000_000 else { continue }
          var item = make(dir, child.path, child, locks)
          if private_ {
            lock(&item, "Needed by an app", "An app or editor extension runs from this folder. Removing it would break the app.")
          } else if manager(locks) == nil {
            lock(&item, "No lockfile", "Without a lockfile, the same versions might not come back. Install once to create it, then scan again.")
          }
          found.append(item)
          continue
        }
        if dir === scan.root, ["Library", ".Trash", "Applications", ".npm", ".bun", ".cache", "go"].contains(child.name) { continue }
        if child.name == ".git" || child.name.hasSuffix(".app") { continue }
        visit(child, locks, private_ || (dir === scan.root && child.name.hasPrefix(".")) || child.name.hasPrefix(".") && child.name != ".next" && dir.children.count == 0)
      }
    }
    if scan.root.path == base || base != home { visit(scan.root, [], false) }
    return collapse(found).sorted { $0.bytes > $1.bytes }
  }

  /// Editor extensions come by the dozen. Show them per editor, with the count.
  private static func collapse(_ items: [Item]) -> [Item] {
    var out = items.filter { $0.locked != "Needed by an app" }
    let groups = Dictionary(grouping: items.filter { $0.locked == "Needed by an app" }) { item -> String in
      "~/" + item.paths[0].tilde.dropFirst(2).split(separator: "/").prefix(2).joined(separator: "/")
    }
    for (folder, list) in groups {
      var item = list[0]
      item = Item(id: "project:" + folder, section: .projects, group: "kept", name: folder, detail: plural(list.count, "folder"), bytes: list.reduce(0) { $0 + $1.bytes }, method: .trash, paths: list.flatMap(\.paths), roots: [])
      item.locked = "Needed by an app"
      item.lockReason = list[0].lockReason
      item.parts = list.map { Part($0.paths[0].folder.fileName, $0.bytes) }.top()
      out.append(item)
    }
    return out
  }

  private static func make(_ dir: Dir, _ path: String, _ modules: Dir?, _ locks: Markers) -> Item {
    let project = dir.path
    var item = Item(id: "project:" + project, section: .projects, group: "ready", name: dir.name, detail: project.tilde, bytes: modules?.bytes ?? 0, method: .trash, paths: [path], roots: [project], effect: "The project can't run until you install again. Your code, .env files and lockfile stay.")
    item.manager = manager(locks)
    item.project = project
    item.months = months(since: newest(dir))
    item.tag = age(months: item.months)
    if let modules {
      // Scoped packages are one level deeper.
      let packages = modules.children.flatMap { d in d.name.hasPrefix("@") || d.name == ".pnpm" ? d.children.map { Part(d.name + "/" + $0.name, $0.bytes) } : [Part(d.name, d.bytes)] }
      item.parts = packages.top(5, total: modules.bytes)
    }
    return item
  }
  private static func lock(_ item: inout Item, _ label: String, _ reason: String) {
    item.locked = label; item.lockReason = reason; item.group = "kept"
  }
  private static func manager(_ m: Markers) -> PackageManager? {
    m.contains(.pnpm) ? .pnpm : m.contains(.yarn) ? .yarn : m.contains(.bun) ? .bun : m.contains(.npm) ? .npm : nil
  }
  /// The newest change to the project's own files, leaving out what tools generate.
  private static func newest(_ dir: Dir) -> Int {
    dir.children.reduce(dir.newest) { generated.contains($1.name) ? $0 : max($0, newest($1)) }
  }
}
