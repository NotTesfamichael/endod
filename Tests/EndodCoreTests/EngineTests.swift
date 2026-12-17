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
