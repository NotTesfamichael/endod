import EndodCore
import Foundation

// The endod command. Nothing changes without --run.

setvbuf(stdout, nil, _IOLBF, 0)
var words = Array(CommandLine.arguments.dropFirst())
let really = words.contains("--run")
let json = words.contains("--json")
words.removeAll { $0 == "--run" || $0 == "--json" }
let verb = words.first ?? "help"
let rest = Array(words.dropFirst())
let color = isatty(STDOUT_FILENO) == 1

func paint(_ text: String, _ code: String) -> String { color ? "\u{1B}[\(code)m\(text)\u{1B}[0m" : text }
func gold(_ t: String) -> String { paint(t, "33") }
func dim(_ t: String) -> String { paint(t, "2") }
func fail(_ text: String) -> Never { FileHandle.standardError.write(Data((text + "\n").utf8)); exit(1) }
func pad(_ text: String, _ n: Int) -> String { text.count >= n ? text : text + String(repeating: " ", count: n - text.count) }
func right(_ text: String, _ n: Int) -> String { text.count >= n ? text : String(repeating: " ", count: n - text.count) + text }

func find() -> Findings {
  let engine = Engine()
  if color {
    Thread.detachNewThread {
      while true {
        Thread.sleep(forTimeInterval: 0.1)
        let p = engine.progress()
        FileHandle.standardError.write(Data("\r\u{1B}[K\(p.items.formatted()) items, \(size(p.bytes))".utf8))
      }
    }
  }
  guard let findings = engine.scan() else { fail("The scan stopped.") }
  if color { FileHandle.standardError.write(Data("\r\u{1B}[K".utf8)) }
  return findings
}

func list(_ items: [Item], _ title: String) {
  guard !items.isEmpty else { print("Nothing found."); return }
  if json {
    let rows = items.map { ["id": $0.id, "name": $0.name, "bytes": $0.bytes, "paths": $0.paths, "locked": $0.locked ?? "", "recommended": $0.recommended] as [String: Any] }
    print(String(decoding: try! JSONSerialization.data(withJSONObject: rows, options: [.prettyPrinted, .sortedKeys]), as: UTF8.self))
    return
  }
  print("\(title)  \(gold(size(items.filter(\.selectable).reduce(0) { $0 + $1.bytes })))\n")
  for item in items {
    let name = item.section == .caches ? item.id : item.section == .projects ? item.project?.tilde ?? item.name : item.paths.first?.tilde ?? item.name
    let note = item.locked ?? item.tag
    print("  \(right(size(item.bytes), 8))  \(item.recommended && item.selectable ? gold("*") : " ") \(pad(name, 34)) \(dim(note))")
  }
}

/// Matches what the user typed to items: an id, a name, or a path.
func pick(_ items: [Item], _ wanted: [String]) -> [Item] {
  wanted.flatMap { word -> [Item] in
    let full = word.hasPrefix("~") ? (word as NSString).expandingTildeInPath : word
    let found = items.filter { $0.id == word || $0.name.caseInsensitiveCompare(word) == .orderedSame || $0.paths.contains(full) || $0.project == full }
    if found.isEmpty { fail("Nothing found called \(word).") }
    if found.count > 1 { fail("\(word) matches \(found.count) items. Use the full path:\n" + found.map { "  " + ($0.project ?? $0.paths.first ?? $0.id).tilde }.joined(separator: "\n")) }
    return found
  }
}

func clean(_ items: [Item]) {
  let cleaner = Cleaner(dry: !really)
  let receipt = cleaner.run(items)
  for line in receipt.lines { print("  \(right(size(line.bytes), 8))  \(pad(line.name, 26)) \(line.outcome.good ? dim(line.outcome.text) : paint(line.outcome.text, "31"))") }
  print("\n\(gold(receipt.title)).")
  if !really { print(dim("This was a dry run. Add --run to do it.")) }
  else if receipt.trashed > 0 { print(dim("Space comes back when you empty the Trash. To undo: endod log")) }
}

func remove(_ section: Section, _ title: String) {
  let items = find().items(section)
  if rest.first == "rm" { clean(pick(items, Array(rest.dropFirst()))) } else { list(items, title) }
}

func state(_ on: Bool) -> String { on ? gold("on ") : dim("off") }

switch verb {
case "scan":
  let f = find()
  let caches = f.items(.caches).filter(\.selectable)
  print("\(gold(size(caches.filter { $0.recommended && !$0.caution }.reduce(0) { $0 + $1.bytes }))) ready to wash away\n")
  for (name, section, command) in [("Caches", Section.caches, "gc"), ("Projects", .projects, "modules"), ("Files", .files, "big"), ("Apps", .apps, "apps"), ("Leftovers", .leftovers, "daemons")] {
    let items = f.items(section).filter(\.selectable)
    print("  \(right(size(items.reduce(0) { $0 + $1.bytes }), 8))  \(pad(name, 12)) \(dim("\(plural(items.count, "item")), endod \(command)"))")
  }
  print(dim("\n\(f.scan.items.formatted()) items read in \(String(format: "%.1f", f.scan.seconds)) s. \(size(Disk.free())) free of \(size(Disk.total()))."))
  if !f.fullAccess { print(dim("Some folders were skipped. Full Disk Access shows everything.")) }

case "gc":
  let items = find().items(.caches)
  if rest.isEmpty { list(items, "Caches"); print(dim("\n* ready to clean. Try: endod gc --safe, or endod gc npm brew")) }
  else if rest == ["--safe"] { clean(items.filter { $0.recommended && $0.selectable }) }
  else { clean(pick(items, rest)) }

case "modules": remove(.projects, "node_modules")
case "big": remove(.files, "Large files, copies and old downloads")
case "apps":
  if rest.first == "files", let word = rest.dropFirst().first {
    for item in pick(find().items(.apps), [word]) { for p in item.pieces { print("  \(right(size(p.bytes), 8))  \(p.sure ? " " : "?") \(p.path.tilde)  \(dim(p.kind.rawValue))") }; item.notes.forEach { print(dim($0)) } }
    print(dim("\nFiles with ? might belong to the app. They stay, unless you choose them in the Endod window."))
  } else { remove(.apps, "Apps") }

case "map":
  let f = find()
  let path = rest.first.map { ($0 as NSString).expandingTildeInPath } ?? home
  let (folders, items) = Engine.map(f, path)
  if folders.isEmpty && items.isEmpty { fail("Nothing found in \(path.tilde).") }
  for (name, bytes) in (folders.map { ($0.name + "/", $0.bytes) } + items.map { ($0.name, $0.bytes) }).sorted(by: { $0.1 > $1.1 }) { print("  \(right(size(bytes), 8))  \(name)") }

case "ai":
  switch rest.first {
  case "off", "on":
    var settings = Settings.load()
    let ids = rest.dropFirst().filter { $0 != "--all" }
    let known = Set(Intelligence.features.map(\.id))
    if let bad = ids.first(where: { !known.contains($0) }) { fail("No AI feature called \(bad).") }
    let chosen = ids.isEmpty ? known : Set(ids)
    settings.aiOff = rest.first == "off" ? settings.aiOff.union(chosen) : settings.aiOff.subtracting(chosen)
    guard really else { print("Would turn \(rest[0]): \(chosen.sorted().joined(separator: ", "))"); print(dim("Add --run to make the profile and open System Settings.")); break }
    settings.save()
    do { try Profile.offer(aiOff: settings.aiOff, tweaks: settings.profileTweaks); print("Approve the profile in System Settings, Device Management. Then run: endod ai delete --run") }
    catch { Profile.openSettings(); print("Nothing is turned off now. Remove the Endod profile in System Settings to finish.") }
  case "delete":
    let off = Set(Intelligence.features.filter { Intelligence.state($0) == .off }.map(\.id))
    let models = Intelligence.unused(off: off)
    if models.isEmpty { fail("Turn the features off first, or macOS downloads the models again: endod ai off --all --run") }
    guard really else { print("Would delete: " + models.map(\.name).joined(separator: ", ")); print(dim("Add --run to do it.")); break }
    print("Asking macOS to delete the models. This can take a minute.")
    let result = Intelligence.delete(models)
    try? History.shared.add(.init(kind: .models, title: "Apple Intelligence models", detail: result.summary, bytes: result.freed))
    print(result.summary)
  default:
    for f in Intelligence.features { print("  \(state(Intelligence.state(f) == .on))  \(pad(f.id, 15)) \(dim(f.name))") }
    print("\nModels")
    for m in Intelligence.modelStates() {
      print("  \(right(m.bytes.map(size) ?? "?", 8))  \(pad(m.model.name, 24)) \(dim(m.waiting > 0 ? "\(plural(m.waiting, "folder")) waiting for macOS to clear" : m.bytes == nil ? "macOS didn't answer" : ""))")
    }
  }

case "daemons":
  let jobs = Startup.jobs(), groups = Startup.groups(jobs)
  if rest.first == "on" || rest.first == "off", let name = rest.dropFirst().first {
    guard let group = groups.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) else { fail("No background items called \(name).") }
    guard really else { print("Would turn \(rest[0]): \(group.jobs.map(\.label).joined(separator: ", "))"); print(dim("Add --run to do it.")); break }
    do { try Startup.set(group, on: rest[0] == "on"); print("\(group.name) is \(rest[0]).") } catch { fail(error.localizedDescription) }
  } else if rest.first == "prune" { clean(find().items(.leftovers)) }
  else {
    for g in groups { print("  \(state(g.enabled))  \(pad(g.name, 26)) \(dim(g.jobs.map { $0.when.lowercased() }.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }.joined(separator: ", ")))") }
    let gone = jobs.filter(\.missing)
    if !gone.isEmpty { print("\nLeftovers, remove with endod daemons prune"); gone.forEach { print("  \($0.file.tilde)") } }
  }

case "guard":
  for c in Guard.run() { print("  \(pad(c.label, 8)) \(pad(c.name, 28)) \(dim(c.detail))") }

case "flags":
  if rest.first == "on" || rest.first == "off" {
    for id in rest.dropFirst() {
      guard let tweak = Tweaks.find(id) else { fail("No tweak called \(id).") }
      guard really else { print("Would \(rest[0] == "on" ? "set" : "put back"): " + tweak.changes.map(\.words).joined(separator: ", ")); continue }
      if tweak.usesProfile { fail("\(tweak.name) needs a profile. Turn it on in the app.") }
      do { if rest[0] == "on" { try Tweaks.apply(tweak, history: .shared) } else { try Tweaks.undo(tweak, history: .shared) }; print("\(tweak.name): \(rest[0])") } catch { fail(error.localizedDescription) }
    }
    if !really { print(dim("Add --run to do it.")) }
  } else if json {
    let rows = Tweaks.all.map { ["id": $0.id, "group": $0.group, "name": $0.name, "detail": $0.detail, "note": $0.note, "restart": $0.restart ?? "", "changes": $0.changes.map { ($0.profile ? "Profile: " : "") + $0.words }] as [String: Any] }
    print(String(decoding: try! JSONSerialization.data(withJSONObject: rows, options: [.prettyPrinted, .sortedKeys]), as: UTF8.self))
  } else {
    for group in Tweaks.groups { print("\n\(group)"); for t in Tweaks.all where t.group == group { print("  \(state(Tweaks.applied(t)))  \(pad(t.id, 18)) \(dim(t.name))") } }
  }

case "cron":
  if rest.first == "run", let job = rest.dropFirst().first.flatMap(Autopilot.Job.init) { print(Autopilot.run(job)) }
  else { for j in Autopilot.Job.allCases { print("  \(state(Autopilot.isOn(j)))  \(j.name)") }; print(dim("Turn these on in the app.")) }

case "log":
  let entries = History.shared.entries()
  if entries.isEmpty { print("No changes yet.") }
  for (i, e) in entries.prefix(40).enumerated() { print("  \(right("\(i + 1)", 3))  \(e.date.formatted(date: .abbreviated, time: .shortened))  \(pad(e.title, 26)) \(dim(e.undone ? "Put back" : e.detail))") }
  if entries.contains(where: \.canUndo) { print(dim("\nPut something back with: endod revert <number> --run")) }

case "revert":
  let entries = History.shared.entries()
  guard let n = rest.first.flatMap(Int.init), entries.indices.contains(n - 1) else { fail("Give the number from endod log.") }
  let e = entries[n - 1]
  guard e.canUndo else { fail("\(e.title) can't be put back.") }
  guard really else { print("Would put back \(e.title)."); print(dim("Add --run to do it.")); break }
  do {
    if e.kind == .tweak, let t = e.subject.flatMap(Tweaks.find) { try Tweaks.undo(t, history: .shared) }
    else if e.kind == .startup, let g = Startup.groups(Startup.jobs()).first(where: { $0.id == e.subject }) { try Startup.set(g, on: !g.enabled); try History.shared.markUndone(e.id) }
    else { try History.shared.putBack(e) }
    print("\(e.title) is back.")
  } catch { fail(error.localizedDescription) }

case "bench":
  let path = rest.first.map { ($0 as NSString).expandingTildeInPath } ?? home + "/Library/Caches"
  let r = DiskScanner().scan(path)
  print("\(r.items.formatted()) items, \(r.root.bytes / 1024) KB in \(String(format: "%.2f", r.seconds)) s")

default:
  print("""
    endod (እንዶድ) washes a Mac. Nothing changes until you add --run.

      endod scan                what can go
      endod gc [--safe | names] caches
      endod modules [rm path]   node_modules by project
      endod big [rm path]       large files, exact copies, old downloads
      endod apps [files | rm name]  uninstall apps with their files
      endod map [path]          what fills a folder
      endod ai [off | on | delete]   Apple Intelligence and its models
      endod daemons [off name]  what starts in the background
      endod guard               security checks
      endod flags [on | off id] macOS settings
      endod cron                scheduled jobs
      endod log                 what Endod changed
      endod revert number       put something back
    """)
}
