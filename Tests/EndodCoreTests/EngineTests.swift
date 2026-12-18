import Foundation
import Testing
@testable import EndodCore

/// A made-up home folder that disappears after each test.
final class Fake {
  let base: String
  init() {
    let path = NSTemporaryDirectory() + "endod-test-" + UUID().uuidString
    try! FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: true)
    base = String(cString: realpath(path, nil))
  }
  deinit { try? FileManager.default.removeItem(atPath: base) }
  @discardableResult func file(_ path: String, _ bytes: Int = 10, fill: UInt8 = 7) -> String {
    let full = base + "/" + path
    try! FileManager.default.createDirectory(atPath: full.folder, withIntermediateDirectories: true)
    try! Data(repeating: fill, count: bytes).write(to: URL(fileURLWithPath: full))
    return full
  }
  func link(_ path: String, to: String) { symlink(to, base + "/" + path) }
  func exists(_ path: String) -> Bool { var s = stat(); return lstat(base + "/" + path, &s) == 0 }
  var history: History { History(base + "/history.json") }
  func cleaner(dry: Bool) -> Cleaner { var c = Cleaner(dry: dry); c.history = history; c.base = base; return c }
  func cache(_ path: String) -> Item { Item(id: "t", section: .caches, name: "t", bytes: 1, method: .delete, paths: [base + "/" + path], roots: [base + "/" + path]) }
}

@Suite struct ScannerTests {
  @Test func matchesDu() {
    let f = Fake()
    for i in 0..<300 { f.file("a/\(i % 17)/b\(i % 5)/file\(i)", 1000 * i) }
    let result = DiskScanner().scan(f.base)
    let du = Shell.run("/usr/bin/du", ["-sk", f.base]).output.split(separator: "\t")[0]
    #expect(result.root.bytes / 1024 == Int64(du)!)
    #expect(result.root.files == 300)
    #expect(result.dir(f.base + "/a/3/b3") != nil)
    #expect(result.dir(f.base + "/a/nope") == nil)
  }
  @Test func countsHardLinksOnce() {
    let f = Fake()
    let a = f.file("a", 1_000_000)
    let one = DiskScanner().scan(f.base).root.bytes
    link(a, f.base + "/b")
    #expect(DiskScanner().scan(f.base).root.bytes == one)
  }
  @Test func neverEntersLinks() {
    let f = Fake(), other = Fake()
    other.file("big", 5_000_000)
    f.link("way", to: other.base)
    #expect(DiskScanner().scan(f.base).root.bytes == 0)
  }
  @Test func skipsAndStops() {
    let f = Fake()
    f.file("keep/a", 5000); f.file("skip/b", 5000)
    var o = DiskScanner.Options(); o.skip = [f.base + "/skip"]
    #expect(DiskScanner(o).scan(f.base).dir(f.base + "/skip") == nil)
    let s = DiskScanner(); s.stop()
    #expect(s.scan(f.base).complete == false)
  }
}

@Suite struct SafetyTests {
  func refuses(_ path: String, _ f: Fake, contents: Bool = false) -> Bool {
    (try? Safety.check(path, roots: [f.base], contents: contents, base: f.base)) == nil
  }
  @Test func refusesWhatMatters() {
    let f = Fake()
    for p in [".ssh/id", "Library/Keychains/x", "Library/Mobile Documents/x", "Documents/a", "Library/Caches/x", ".aws/credentials", ".config/gcloud/x"] { f.file(p) }
    #expect(refuses(f.base, f))
    for p in [".ssh", ".ssh/id", ".SSH/id", "Library", "library", "Documents", "Library/Caches", "Library/Keychains", "Library/Keychains/x", "Library/Mobile Documents/x", ".aws", ".config", ".config/gcloud/x"] {
      #expect(refuses(f.base + "/" + p, f), "\(p)")
    }
    #expect(refuses(f.base + "/Library", f, contents: true))
    #expect(refuses(f.base + "/Documents/../.ssh/id", f))
    #expect(refuses(f.base + "//Documents/a", f))
    #expect(refuses("Documents/a", f))
    #expect(refuses("/usr/bin/true", f))
    #expect((try? Safety.check("/usr/bin/true", roots: ["/"], base: f.base)) == nil)
    #expect(!refuses(f.base + "/Documents/a", f))
    #expect(!refuses(f.base + "/Library/Caches/x", f))
  }
  @Test func refusesPathsThroughLinks() {
    let f = Fake(), other = Fake()
    other.file("in/x")
    f.link("way", to: other.base)
    #expect(refuses(f.base + "/way/in", f))
    #expect(refuses(f.base + "/way", f, contents: true))
  }
  @Test func noticesOpenFiles() {
    let f = Fake()
    let path = f.file("cache/a")
    let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/tail"); p.arguments = ["-f", path]
    p.standardOutput = FileHandle.nullDevice
    try! p.run(); defer { p.terminate() }
    Thread.sleep(forTimeInterval: 0.5)
    #expect(Safety.openBy([f.base + "/cache"]) == "tail")
    #expect(Safety.openBy([f.base + "/cach"]) == nil)
    let r = f.cleaner(dry: false).run([f.cache("cache")])
    #expect(!r.lines[0].outcome.good && f.exists("cache/a"))
  }
}

@Suite struct CleanerTests {
  @Test func dryRunChangesNothing() {
    let f = Fake(); f.file("c/a/b", 5000)
    let r = f.cleaner(dry: true).run([f.cache("c")])
    #expect(r.lines[0].outcome.good && f.exists("c/a/b") && f.history.entries().isEmpty)
  }
  @Test func deletesContentsButNotLinkTargets() {
    let f = Fake(), other = Fake()
    other.file("precious")
    f.file("c/a/b", 500_000); f.file("c/.hidden"); f.link("c/way", to: other.base)
    chmod(f.base + "/c/a", 0o500)
    let r = f.cleaner(dry: false).run([f.cache("c")])
    #expect(r.lines[0].outcome.good)
    #expect(r.deleted >= 500_000)
    #expect(f.exists("c") && !f.exists("c/a") && !f.exists("c/.hidden") && !f.exists("c/way"))
    #expect(other.exists("precious"))
    #expect(f.history.entries().count == 1)
  }
  @Test func keepsTheLastCopy() {
    let f = Fake()
    let a = f.file("a", 900), b = f.file("b", 900)
    var item = Item(id: "x", section: .files, name: "b", bytes: 900, method: .trash, paths: [b], roots: [f.base])
    item.keeps = a; item.keepsLength = 900
    unlink(a)
    #expect(!f.cleaner(dry: false).run([item]).lines[0].outcome.good && f.exists("b"))
  }
  @Test func reportsWhatItIsDoing() {
    final class Seen: @unchecked Sendable { var steps: [String] = []; var bytes: Int64 = 0 }
    let f = Fake(), seen = Seen()
    for i in 0..<900 { f.file("c/\(i)", 5000) }
    var done: [String] = []
    let r = f.cleaner(dry: false).run([f.cache("c")], live: { seen.steps.append($0.step); seen.bytes = max(seen.bytes, $0.bytes) }, done: { done.append($0.id) })
    #expect(seen.steps.first == "Checking that nothing is using it" && seen.steps.last == "Deleting files")
    #expect(seen.bytes > 0 && seen.bytes <= r.deleted && done == r.lines.map(\.id))
  }
  @Test func lockedItemsAreSkipped() {
    let f = Fake(); f.file("c/a")
    var item = f.cache("c"); item.locked = "Locked"
    #expect(!f.cleaner(dry: false).run([item]).lines[0].outcome.good && f.exists("c/a"))
  }
  @Test func brokenHistoryStopsEverything() {
    let f = Fake(); f.file("c/a"); f.file("history.json", 10)
    #expect(!f.cleaner(dry: false).run([f.cache("c")]).lines[0].outcome.good && f.exists("c/a"))
  }
  @Test func keepsRecentLogs() {
    let f = Fake()
    let old = f.file("logs/old"); f.file("logs/new")
    utimes(old, [timeval(tv_sec: 1_000_000_000, tv_usec: 0), timeval(tv_sec: 1_000_000_000, tv_usec: 0)])
    var item = f.cache("logs"); item.method = .oldLogs
    _ = f.cleaner(dry: false).run([item])
    #expect(!f.exists("logs/old") && f.exists("logs/new"))
  }
  @Test func trashCanBePutBack() throws {
    let f = Fake(); f.file("stuff/endod-test-file", 2000)
    let item = Item(id: "t", section: .files, name: "t", bytes: 2000, method: .trash, paths: [f.base + "/stuff/endod-test-file"], roots: [f.base])
    let r = f.cleaner(dry: false).run([item])
    #expect(r.lines[0].outcome.good && !f.exists("stuff/endod-test-file"))
    let entry = try #require(f.history.entries().first)
    try f.history.putBack(entry)
    #expect(f.exists("stuff/endod-test-file"))
    #expect(f.history.entries().first?.canUndo == false)
  }
}

@Suite struct FindingTests {
  @Test func projects() {
    let f = Fake()
    f.file("dev/app/package.json"); f.file("dev/app/package-lock.json"); f.file("dev/app/node_modules/next/x", 3_000_000)
    f.file("dev/app/node_modules/next/node_modules/y/z", 2_000_000)
    f.file("dev/mono/package.json"); f.file("dev/mono/pnpm-lock.yaml")
    f.file("dev/mono/packages/one/package.json"); f.file("dev/mono/packages/one/node_modules/a/b", 2_000_000)
    f.file("dev/nolock/package.json"); f.file("dev/nolock/node_modules/a/b", 2_000_000)
    f.file("dev/notproject/node_modules/a/b", 2_000_000)
    f.file(".vscode/extensions/x/package.json"); f.file(".vscode/extensions/x/node_modules/a", 2_000_000)
    let items = Projects.items(DiskScanner().scan(f.base), base: f.base)
    let open = items.filter { $0.locked == nil }
    #expect(Set(open.map(\.name)) == ["app", "one"])
    #expect(open.first { $0.name == "one" }?.manager == .pnpm)
    #expect(items.first { $0.name == "nolock" }?.locked == "No lockfile")
    #expect(items.filter { $0.locked == "Needed by an app" }.count == 1)
    #expect(!items.contains { $0.paths.contains { $0.contains("notproject") } })
  }
  @Test func copiesKeepTheOldest() {
    let f = Fake()
    let a = f.file("Movies/a", 60_000_000), b = f.file("Desktop/b", 60_000_000)
    f.file("Movies/c", 60_000_000, fill: 9)
    f.file("Library/d", 60_000_000)
    utimes(a, [timeval(tv_sec: 1_000_000_000, tv_usec: 0), timeval(tv_sec: 1_000_000_000, tv_usec: 0)])
    let items = Files.duplicates(DiskScanner().scan(f.base).bigFiles.filter { !$0.path.contains("/Library/") }, f.base)
    #expect(items.count == 1 && items[0].paths == [b])
  }
  @Test func caches() {
    let f = Fake()
    f.file(".bun/install/cache/x", 3_000_000); f.file(".m2/repository/y", 3_000_000); f.file("Library/Caches/com.example.tool/z", 40_000_000)
    let items = Caches.items(DiskScanner().scan(f.base), base: f.base).filter { $0.id != "simulators" }
    #expect(items.first { $0.id == "bun" }?.recommended == true)
    #expect(items.first { $0.id == "maven" }?.recommended == false)
    #expect(items.first { $0.id == "cache:com.example.tool" }?.recommended == false)
  }
  @Test func everyRuleIsAllowed() {
    let f = Fake()
    for rule in Caches.rules { for p in rule.paths {
      f.file(p + "/x")
      #expect(throws: Never.self) { try Safety.check(f.base + "/" + p, roots: [f.base + "/" + p], contents: true, base: f.base) }
    } }
    #expect(Set(Caches.rules.map(\.id)).count == Caches.rules.count)
  }
}

@Suite struct SettingTests {
  @Test func tweakSavesAndRestores() throws {
    let f = Fake(), domain = "app.endod.test." + UUID().uuidString
    defer { Shell.run("/usr/bin/defaults", ["delete", domain]) }
    let tweak = Tweak(id: "x", group: "", name: "X", detail: "", changes: [
      Change(domain: domain, key: "a", value: .bool(true), profile: false), Change(domain: domain, key: "b", value: .int(5), profile: false)], restart: nil)
    Tweaks.write(domain, "b", 3)
    try Tweaks.apply(tweak, history: f.history, test: true)
    #expect(Tweaks.applied(tweak))
    try Tweaks.undo(tweak, history: f.history, test: true)
    #expect(Tweaks.current(tweak.changes[0]) == nil && Tweaks.current(tweak.changes[1]) as? Int == 3)
  }
  @Test func tweakIDsAreUnique() { #expect(Set(Tweaks.all.map(\.id)).count == Tweaks.all.count); #expect(Tweaks.all.allSatisfy { Tweaks.groups.contains($0.group) }) }
  @Test func profileHoldsOnlyWhatWasChosen() throws {
    let data = try Profile.build(aiOff: ["writing"], tweaks: ["ads"])
    let text = String(decoding: data, as: UTF8.self)
    #expect(text.contains("allowWritingTools") && text.contains("allowApplePersonalizedAdvertising"))
    #expect(!text.contains("allowGenmoji") && !text.contains("endod-blocked"))
    #expect(throws: Problem.self) { try Profile.build(aiOff: [], tweaks: []) }
    let all = String(decoding: try Profile.build(aiOff: Set(Intelligence.all.map(\.id)), tweaks: []), as: UTF8.self)
    #expect(all.contains("DownloadServerBaseURLOverride-com.apple.MobileAsset.UAF.FM.GenerativeModels"))
  }
  @Test func modelsStayWhileOneFeatureNeedsThem() {
    let all = Set(Intelligence.features.map(\.id))
    #expect(Intelligence.unused(off: all).contains { $0.id == "com.apple.modelcatalog" })
    #expect(!Intelligence.unused(off: all.subtracting(["mail"])).contains { $0.id == "com.apple.modelcatalog" })
    #expect(Intelligence.unused(off: []).isEmpty)
  }
  @Test func autopilotOnlyTouchesChosenCaches() {
    var s = Settings(); s.chosen = ["a", "trash"]
    var a = Item(id: "a", section: .caches, name: "", bytes: 1, method: .delete, paths: [], roots: [])
    let trash = Item(id: "trash", section: .caches, name: "", bytes: 1, method: .emptyTrash, paths: [], roots: [])
    let b = Item(id: "b", section: .caches, name: "", bytes: 1, method: .delete, paths: [], roots: [])
    #expect(Autopilot.allowed([a, b, trash], s).map(\.id) == ["a"])
    a.locked = "x"
    #expect(Autopilot.allowed([a], s).isEmpty)
    #expect(Settings().dryRun)
  }
  @Test func sizesAndQuotes() {
    #expect(size(0) == "0" && size(1_500_000_000) == "1.5 GB" && size(45_000_000) == "45 MB")
    #expect(Shell.quote("a'b; rm") == "'a'\\''b; rm'")
  }
}

@Suite struct LiveTests {
  private func scan(_ f: Fake) -> Findings { Findings(scan: DiskScanner().scan(f.base), items: [], groups: [], fullAccess: true, pending: []) }
  private func same(_ f: Fake, _ found: Findings) -> Bool {
    let fresh = DiskScanner().scan(f.base).root, now = found.scan.root
    func shape(_ d: Dir, _ path: String) -> [String: Int64] { d.children.reduce(into: [path: d.bytes]) { $0.merge(shape($1, path + "/" + $1.name)) { a, _ in a } } }
    return shape(fresh, "") == shape(now, "") && fresh.files == now.files
  }
  @Test func followsChangesMadeOutside() {
    let f = Fake()
    for i in 0..<40 { f.file("app/node_modules/p\(i)/x", 50_000) }
    f.file("app/package.json"); f.file("app/package-lock.json"); f.file("other/y", 9000)
    let e = Engine(base: f.base)
    var found = scan(f)
    found.items = Projects.items(found.scan, base: f.base)
    #expect(found.items.count == 1)
    // The deleted folders themselves are reported too, as macOS does.
    try! FileManager.default.removeItem(atPath: f.base + "/app/node_modules")
    var patch = e.patch(found, [f.base + "/app": false, f.base + "/app/node_modules": false, f.base + "/app/node_modules/p3": false])
    #expect(patch.projects)
    Engine.apply(patch)
    #expect(same(f, found) && e.update(found, patch).items.isEmpty)
    // New folders, grown files and a full re-read.
    f.file("app/node_modules/new/deep/z", 3_000_000); f.file("other/y", 90_000); f.file("other/more/q", 70_000)
    patch = e.patch(found, [f.base + "/app": false, f.base + "/other": true, f.base + "/other/more": false])
    Engine.apply(patch)
    #expect(same(f, found) && e.update(found, patch).items.count == 1)
  }
}

@Suite struct UninstallTests {
  private let me = Apps.Identity(id: "com.maker.tool", names: ["toolbox"])
  @Test func knowsWhatBelongs() {
    let beta = Apps.Identity(id: "com.maker.tool.beta", names: ["toolboxbeta"])
    func m(_ s: String, names: Bool = false) -> Bool? { Apps.match(s, me, [beta], names: names) }
    #expect(m("com.maker.tool") == true && m("com.maker.tool.plist") == true && m("com.maker.tool.savedState") == true)
    #expect(m("com.maker.tool.helper") == true && m("com.maker.tool.beta.plist") == nil && m("com.maker.toolkit") == nil)
    #expect(m("ABCDE12345.com.maker.tool") == true && m("group.com.maker.tool.shared") == false && m("group.com.maker") == nil)
    #expect(m("Toolbox", names: true) == true && m("Toolbox") == nil && m("Tool", names: true) == nil)
    #expect(Apps.match("Toolbox", me, [Apps.Identity(id: "org.x.y", names: ["toolbox"])], names: true) == nil)
  }
  @Test func findsFilesAndOnlyOffersTheUnsureOnes() {
    let f = Fake()
    f.file("Library/Application Support/Toolbox/a", 5000); f.file("Library/Application Support/Maker/Toolbox/b", 5000); f.file("Library/Application Support/Maker/Else/b", 5000)
    f.file("Library/Preferences/com.maker.tool.plist"); f.file("Library/ToolboxData/work.sql", 5000); f.file(".toolbox/c", 5000); f.file("Library/Keychains/toolbox")
    let found = Apps.find(me, [], Apps.Library(f.base, system: f.base + "/none"), DiskScanner().scan(f.base), f.base)
    let sure = Set(found.filter(\.sure).map { $0.path.dropFirst(f.base.count + 1) }), maybe = Set(found.filter { !$0.sure }.map { $0.path.dropFirst(f.base.count + 1) })
    #expect(sure == ["Library/Application Support/Toolbox", "Library/Application Support/Maker/Toolbox", "Library/Preferences/com.maker.tool.plist"])
    #expect(maybe == ["Library/ToolboxData", ".toolbox"])
  }
  @Test func asksFirstThenRemovesEverythingAndCanUndo() throws {
    let f = Fake(), name = "EndodTest\(Int.random(in: 1000...9999))"
    f.file("\(name).app/Contents/x", 5000); f.file("data/\(name)/y", 5000); f.file("data/maybe/z", 5000)
    let app = f.base + "/\(name).app", data = f.base + "/data/\(name)", maybe = f.base + "/data/maybe"
    var item = Item(id: "app:" + app, section: .apps, name: name, bytes: 0, method: .trash, paths: [], roots: [app, f.base + "/data"])
    item.pieces = [Piece(path: app, kind: .app, bytes: 5000, sure: true), Piece(path: data, kind: .data, bytes: 5000, sure: true), Piece(path: maybe, kind: .data, bytes: 5000, sure: false)]
    item = item.choosing([app, data])
    var asked = 0
    var c = f.cleaner(dry: false)
    c.approve = { _ in asked += 1; return false }
    #expect(!c.run([item]).lines[0].outcome.good && asked == 1 && f.exists("\(name).app/Contents/x") && f.exists("data/\(name)/y"))
    c.approve = { _ in true }
    let r = c.run([item])
    #expect(r.lines[0].outcome.good && r.trashed == 10000)
    #expect(!f.exists("\(name).app") && !f.exists("data/\(name)") && f.exists("data/maybe/z"))
    try f.history.putBack(f.history.entries()[0])
    #expect(f.exists("\(name).app/Contents/x") && f.exists("data/\(name)/y"))
  }
  @Test func choosingNeverAddsPaths() {
    var item = Item(id: "app:x", section: .apps, name: "x", bytes: 0, method: .trash, paths: [], roots: ["/Applications/X.app"])
    item.pieces = [Piece(path: "/Applications/X.app", kind: .app, bytes: 5, sure: true), Piece(path: "/tmp/x", kind: .data, bytes: 3, sure: false)]
    #expect(item.choosing(["/Applications/X.app", "/etc/hosts"]).paths == ["/Applications/X.app"])
    #expect(item.choosing(["/tmp/x"]).bytes == 3 && !item.choosing(["/tmp/x"]).removesApp)
  }
  @Test func orphansNeedANameNoAppHas() {
    let f = Fake()
    f.file("Library/Application Support/com.gone.app/a", 900_000); f.file("Library/Caches/com.maker.other/a", 900_000); f.file("Library/Caches/com.apple.thing/a", 900_000)
    let list = Apps.orphans([me], Apps.Library(f.base, system: f.base + "/none"), DiskScanner().scan(f.base), f.base, knows: { _ in false })
    #expect(list.map(\.id) == ["left:com.gone.app"] && !list[0].recommended)
  }
}

@Suite struct TouchForSudoTests {
  /// Runs the setup line on a copy of Apple's template in a temporary folder. The real file is never touched.
  private func run(_ on: Bool, _ file: String, _ template: String) -> Shell.Result {
    Shell.run("/bin/sh", ["-c", Guard.touchScript(on, file: file, template: template)])
  }
  private func folder() throws -> String {
    let dir = NSTemporaryDirectory() + "endod-touch-" + UUID().uuidString
    try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    try "# sudo_local: local config file\n# uncomment following line to enable Touch ID for sudo\n#auth       sufficient     pam_tid.so\n".write(toFile: dir + "/template", atomically: true, encoding: .utf8)
    return dir
  }
  private func lines(_ file: String) -> [String] { ((try? String(contentsOfFile: file, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init) }

  @Test func turnsOnFromTheTemplateAndOffAgain() throws {
    let dir = try folder(); defer { try? FileManager.default.removeItem(atPath: dir) }
    let file = dir + "/sudo_local"
    #expect(run(true, file, dir + "/template").ok)
    #expect(lines(file).filter { $0.hasPrefix("auth") && $0.contains("pam_tid.so") }.count == 1)
    #expect(lines(file).count == 3)
    // Running it again changes nothing.
    #expect(run(true, file, dir + "/template").ok)
    #expect(lines(file).filter { $0.contains("pam_tid.so") }.count == 1)
    #expect(run(false, file, dir + "/template").ok)
    #expect(lines(file).contains("#auth       sufficient     pam_tid.so"))
    #expect(!lines(file).contains { $0.hasPrefix("auth") })
  }

  @Test func keepsOtherLinesInAnExistingFile() throws {
    let dir = try folder(); defer { try? FileManager.default.removeItem(atPath: dir) }
    let file = dir + "/sudo_local"
    try "auth       sufficient     pam_smartcard.so\n".write(toFile: file, atomically: true, encoding: .utf8)
    #expect(run(true, file, dir + "/template").ok)
    #expect(lines(file) == ["auth       sufficient     pam_smartcard.so", "auth       sufficient     pam_tid.so"])
    #expect(run(false, file, dir + "/template").ok)
    #expect(lines(file) == ["auth       sufficient     pam_smartcard.so", "#auth       sufficient     pam_tid.so"])
  }
}

@Suite struct RootLineTests {
  /// Runs the line as this user: the user switch does nothing, but the command and its quotes must come through unchanged.
  @Test func runsTheSameCommandAndKeepsItsStatus() {
    let said = Shell.run("/bin/sh", ["-c", Approval.rootLine("echo 'it'\"'\"'s \"fine\"'; exit 3")])
    #expect(said.output == "it's \"fine\"")
    #expect(said.status == 3)
    #expect(Shell.run("/bin/sh", ["-c", Approval.rootLine("/usr/bin/id -u")]).output == String(getuid()))
  }
}

@Suite struct EraseTests {
  /// Deleting for good removes the folder and everything in it, and a link inside is removed, never followed.
  @Test func deletesTheWholeFolderButNotWhatALinkPointsTo() throws {
    let fake = Fake()
    let outside = fake.file("keep/precious.txt", 50)
    fake.file("App.app/Contents/MacOS/App", 4000)
    fake.file("App.app/Contents/Info.plist", 100)
    fake.link("App.app/Contents/shortcut", to: outside.folder)
    let out = try Remover.erase(fake.base + "/App.app")
    #expect(out.failed == 0)
    #expect(!FileManager.default.fileExists(atPath: fake.base + "/App.app"))
    #expect(FileManager.default.fileExists(atPath: outside))
  }
  @Test func aLinkByItselfIsRemovedNotFollowed() throws {
    let fake = Fake()
    let outside = fake.file("keep/precious.txt", 50)
    fake.link("Old.app", to: outside.folder)
    _ = try Remover.erase(fake.base + "/Old.app")
    var info = stat()
    #expect(lstat(fake.base + "/Old.app", &info) != 0)
    #expect(FileManager.default.fileExists(atPath: outside))
  }
}
