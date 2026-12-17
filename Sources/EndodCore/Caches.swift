import AppKit
import Foundation

/// The rules for finding caches. A rule describes a place on any Mac; it never names a person or a project.
struct Rule {
  let id: String, group: String, name: String, detail: String
  let paths: [String]
  var method: Method = .delete
  var recommended = true
  var tag = ""
  var apps: [String] = []
  let effect: String
}

public enum Caches {
  public static let groups = [("dev", "Developer tools"), ("web", "Browsers"), ("xcode", "Xcode"), ("app", "Other apps"), ("system", "System")]

  private static func dev(_ id: String, _ name: String, _ detail: String, _ paths: [String], _ method: Method = .delete, on: Bool = true, tag: String = "", then effect: String) -> Rule {
    Rule(id: id, group: "dev", name: name, detail: detail, paths: paths, method: method, recommended: on, tag: tag, effect: effect)
  }
  private static func web(_ id: String, _ name: String, _ paths: [String], _ app: String) -> Rule {
    Rule(id: id, group: "web", name: name, detail: "Saved pages and images", paths: paths, apps: [app], effect: "You stay signed in. History, bookmarks and extensions stay. Pages load slower once.")
  }
  private static func app(_ id: String, _ name: String, _ detail: String, _ paths: [String], _ apps: [String], _ effect: String) -> Rule {
    Rule(id: id, group: "app", name: name, detail: detail, paths: paths, apps: apps, effect: effect)
  }
  /// Cache folders that apps built on Chromium keep in their support folder.
  private static func chromium(_ folder: String) -> [String] {
    ["Cache", "Code Cache", "GPUCache", "DawnWebGPUCache", "DawnGraphiteCache", "Service Worker/CacheStorage"].map { "Library/Application Support/\(folder)/\($0)" }
  }

  static let rules: [Rule] = [
    dev("npm", "npm", "Downloaded packages", [".npm/_cacache", ".npm/_logs"], .tool("npm", ["cache", "clean", "--force"]), then: "The next install downloads packages again. Installed projects keep working."),
    dev("npx", "npx tools", "Tools you ran with npx", [".npm/_npx"], then: "npx downloads a tool again the next time you run it."),
    dev("yarn", "Yarn", "Downloaded packages", ["Library/Caches/Yarn", ".yarn/berry/cache"], then: "The next install downloads packages again."),
    dev("pnpm", "pnpm store", "Shared packages", ["Library/pnpm/store"], .tool("pnpm", ["store", "prune"]), on: false, tag: "Up to", then: "Only packages that no project uses are removed, so you get back part of this size."),
    dev("bun", "Bun", "Downloaded packages", [".bun/install/cache"], then: "The next bun install downloads packages again."),
    dev("deno", "Deno", "Downloaded modules", ["Library/Caches/deno"], then: "Scripts download their modules again."),
    dev("gobuild", "Go build cache", "Compiled packages", ["Library/Caches/go-build"], .tool("go", ["clean", "-cache"]), then: "The next build of each Go project takes longer, once."),
    dev("gomod", "Go modules", "Source code of dependencies", ["go/pkg/mod"], .tool("go", ["clean", "-modcache"]), on: false, tag: "Large download", then: "Every Go project downloads its modules again, so you need a connection for the next build."),
    dev("cargo", "Cargo", "Downloaded crates", [".cargo/registry/cache", ".cargo/registry/src", ".cargo/git/checkouts"], on: false, tag: "Large download", then: "Rust projects download their crates again."),
    dev("gradle", "Gradle", "Android and Java builds", [".gradle/caches", ".gradle/daemon"], then: "The next Android or Java build takes longer, once."),
    dev("maven", "Maven", "Java libraries", [".m2/repository"], on: false, tag: "Large download", then: "Java builds download their libraries again. Libraries you installed by hand don't come back."),
    dev("pip", "pip", "Downloaded Python packages", ["Library/Caches/pip"], then: "Virtual environments keep working. New ones download packages again."),
    dev("uv", "uv", "Python packages and tools", [".cache/uv"], .tool("uv", ["cache", "clean"]), then: "Virtual environments keep working. New ones download packages again."),
    dev("poetry", "Poetry", "Downloaded Python packages", ["Library/Caches/pypoetry/cache", "Library/Caches/pypoetry/artifacts"], then: "The next install downloads packages again."),
    dev("brew", "Homebrew", "Downloads and old versions", ["Library/Caches/Homebrew"], .tool("brew", ["cleanup", "--prune=all", "-s"]), then: "Installed tools stay. Homebrew also removes old versions you no longer use."),
    dev("pods", "CocoaPods", "Downloaded pods", ["Library/Caches/CocoaPods"], then: "The next pod install downloads pods again."),
    dev("spm", "Swift packages", "Downloaded packages", ["Library/Caches/org.swift.swiftpm"], then: "Swift projects download their packages again."),
    dev("carthage", "Carthage", "Downloaded frameworks", ["Library/Caches/org.carthage.CarthageKit"], then: "Frameworks download and build again."),
    dev("composer", "Composer", "Downloaded PHP packages", ["Library/Caches/composer", ".composer/cache"], then: "The next install downloads packages again."),
    dev("gems", "Bundler", "Downloaded Ruby gems", [".bundle/cache"], then: "The next bundle install downloads gems again."),
    dev("gyp", "node-gyp", "Node headers", ["Library/Caches/node-gyp"], then: "They download again when a native module builds."),
    dev("playwright", "Playwright browsers", "Browsers for tests", ["Library/Caches/ms-playwright"], on: false, tag: "Needs reinstall", then: "Browser tests fail until you run npx playwright install."),
    dev("puppeteer", "Puppeteer browsers", "Browsers for scripts", [".cache/puppeteer"], on: false, tag: "Needs reinstall", then: "Puppeteer scripts fail until you install its browser again."),
    dev("cypress", "Cypress", "Test runner versions", ["Library/Caches/Cypress"], on: false, tag: "Needs reinstall", then: "Cypress tests fail until you run npx cypress install."),
    dev("electron", "Electron", "Downloaded Electron versions", ["Library/Caches/electron", "Library/Caches/electron-builder"], then: "Electron downloads again when you next build or install."),
    dev("typescript", "TypeScript servers", "Type packages fetched by editors", ["Library/Caches/typescript"], then: "Editors fetch type packages again."),
    dev("prisma", "Prisma engines", "Database engines", [".cache/prisma"], then: "Prisma downloads its engine again on the next generate."),
    dev("hf", "Hugging Face", "Downloaded AI models", [".cache/huggingface"], on: false, tag: "Large download", then: "Models and datasets download again when your code asks for them."),
    dev("android", "Android tools", "Build and emulator caches", [".android/cache", ".android/build-cache"], then: "Android Studio rebuilds them."),

    web("safari", "Safari", ["Library/Caches/com.apple.Safari", "Library/Containers/com.apple.Safari/Data/Library/Caches"], "com.apple.Safari"),
    web("chrome", "Chrome", ["Library/Caches/Google/Chrome"], "com.google.Chrome"),
    web("brave", "Brave", ["Library/Caches/BraveSoftware"], "com.brave.Browser"),
    web("edge", "Edge", ["Library/Caches/Microsoft Edge"], "com.microsoft.edgemac"),
    web("arc", "Arc", ["Library/Caches/Arc", "Library/Caches/company.thebrowser.Browser"], "company.thebrowser.Browser"),
    web("firefox", "Firefox", ["Library/Caches/Firefox", "Library/Caches/Mozilla"], "org.mozilla.firefox"),
    web("opera", "Opera", ["Library/Caches/com.operasoftware.Opera"], "com.operasoftware.Opera"),
    web("vivaldi", "Vivaldi", ["Library/Caches/Vivaldi"], "com.vivaldi.Vivaldi"),

    Rule(id: "derived", group: "xcode", name: "Build data", detail: "DerivedData", paths: ["Library/Developer/Xcode/DerivedData"], apps: ["com.apple.dt.Xcode"], effect: "The next build of each project starts from zero."),
    Rule(id: "xcodecache", group: "xcode", name: "Xcode cache", detail: "Downloads and indexes", paths: ["Library/Caches/com.apple.dt.Xcode"], apps: ["com.apple.dt.Xcode"], effect: "Xcode fetches what it needs again."),
    Rule(id: "previews", group: "xcode", name: "SwiftUI previews", detail: "Simulators made for previews", paths: ["Library/Developer/Xcode/UserData/Previews"], apps: ["com.apple.dt.Xcode"], effect: "The first preview takes longer, once."),
    Rule(id: "support", group: "xcode", name: "Device support", detail: "Debug files for each iOS version", paths: ["iOS", "watchOS", "tvOS", "visionOS"].map { "Library/Developer/Xcode/\($0) DeviceSupport" }, recommended: false, tag: "Needs the device", effect: "Xcode copies them again when you connect a device with that version."),
    Rule(id: "archives", group: "xcode", name: "Archives", detail: "Builds you made for release", paths: ["Library/Developer/Xcode/Archives"], method: .trash, recommended: false, tag: "Check first", effect: "You can't read crash reports for these releases without them."),

    app("spotify", "Spotify", "Streamed songs", ["Library/Caches/com.spotify.client"], ["com.spotify.client"], "Downloaded songs stay. Streams load again."),
    app("slack", "Slack", "Files and images you viewed", chromium("Slack") + ["Library/Caches/com.tinyspeck.slackmacgap"], ["com.tinyspeck.slackmacgap"], "You stay signed in. Images load again."),
    app("discord", "Discord", "Images and videos you viewed", chromium("discord") + ["Library/Caches/com.hnc.Discord"], ["com.hnc.Discord"], "You stay signed in. Images load again."),
    app("teams", "Microsoft Teams", "Files you viewed", ["Library/Caches/com.microsoft.teams2"], ["com.microsoft.teams2"], "You stay signed in."),
    app("vscode", "Visual Studio Code", "Web cache and installers", chromium("Code") + ["CachedData", "CachedExtensionVSIXs", "logs"].map { "Library/Application Support/Code/\($0)" } + ["Library/Caches/com.microsoft.VSCode", "Library/Caches/com.microsoft.VSCode.ShipIt"], ["com.microsoft.VSCode"], "Settings, extensions and open files stay."),
    app("cursor", "Cursor", "Web cache and installers", chromium("Cursor") + ["CachedData", "CachedExtensionVSIXs", "logs"].map { "Library/Application Support/Cursor/\($0)" } + ["Library/Caches/com.todesktop.230313mzl4w4u92", "Library/Caches/com.todesktop.230313mzl4w4u92.ShipIt"], ["com.todesktop.230313mzl4w4u92"], "Settings, extensions and open files stay."),
    app("jetbrains", "JetBrains editors", "Project indexes", ["Library/Caches/JetBrains"], ["com.jetbrains.intellij", "com.jetbrains.intellij.ce", "com.jetbrains.WebStorm", "com.jetbrains.pycharm", "com.jetbrains.goland", "com.jetbrains.PhpStorm", "com.jetbrains.rider", "com.jetbrains.CLion", "com.jetbrains.datagrip"], "Projects are indexed again the first time you open them."),
    app("figma", "Figma", "Files you opened", chromium("Figma") + ["Library/Caches/com.figma.Desktop"], ["com.figma.Desktop"], "Files load again from your account."),
    app("notion", "Notion", "Pages and images you viewed", chromium("Notion") + ["Library/Caches/notion.id"], ["notion.id"], "Pages load again from your account."),
    app("claude", "Claude", "Web cache", chromium("Claude") + ["Library/Caches/com.anthropic.claudefordesktop", "Library/Caches/com.anthropic.claudefordesktop.ShipIt"], ["com.anthropic.claudefordesktop"], "You stay signed in."),
    app("postman", "Postman", "Web cache", chromium("Postman") + ["Library/Caches/com.postmanlabs.mac", "Library/Caches/com.postmanlabs.mac.ShipIt"], ["com.postmanlabs.mac"], "Collections and settings stay."),
    app("zoom", "Zoom", "Web cache", ["Library/Caches/us.zoom.xos"], ["us.zoom.xos"], "Settings and recordings stay."),
    app("adobe", "Adobe", "Shared media cache", ["Library/Application Support/Adobe/Common/Media Cache Files", "Library/Application Support/Adobe/Common/Media Cache"], ["com.adobe.PremierePro", "com.adobe.AfterEffects"], "Video projects prepare their media again when opened."),

    Rule(id: "logs", group: "system", name: "Logs", detail: "Older than 7 days", paths: ["Library/Logs"], method: .oldLogs, effect: "Old crash reports can't be sent to a developer any more."),
    Rule(id: "quicklook", group: "system", name: "Finder previews", detail: "Saved Quick Look pictures", paths: ["Library/Caches/com.apple.QuickLook.thumbnailcache"], effect: "Previews are drawn again."),
    Rule(id: "ipsw", group: "system", name: "iPhone and iPad updates", detail: "Update files from Finder", paths: ["Library/iTunes/iPhone Software Updates", "Library/iTunes/iPad Software Updates"], recommended: false, tag: "Large download", effect: "Finder downloads the file again if you restore that device."),
    Rule(id: "trash", group: "system", name: "Trash", detail: "Everything in the Trash", paths: [".Trash"], method: .emptyTrash, recommended: false, tag: "Permanent", effect: "This can't be undone. History can't put these items back afterwards."),
  ]

  /// Turns the rules into items, with sizes from the finished scan.
  static func items(_ scan: ScanResult, base: String = home) -> [Item] {
    var items: [Item] = []
    var claimed = Set<String>()
    for rule in rules {
      let paths = rule.paths.map { base + "/" + $0 }
      paths.forEach { claimed.insert($0) }
      let found = paths.compactMap { path in scan.dir(path).map { (path, $0) } }
      let denied = found.contains { $0.1.denied }
      guard !found.isEmpty else { continue }
      var bytes = found.reduce(0) { $0 + $1.1.bytes }
      if rule.method == .oldLogs { bytes = oldLogBytes(paths[0]) }
      guard bytes > 1_000_000 || denied else { continue }
      var method = rule.method
      if case .tool(let tool, _) = method, Shell.find(tool) == nil {
        // Without the tool, the safe caches can still be deleted directly.
        guard ["npm", "brew", "gobuild", "uv"].contains(rule.id) else { continue }
        method = .delete
      }
      var item = Item(id: rule.id, section: .caches, group: rule.group, name: rule.name, detail: rule.detail, bytes: bytes, method: method, paths: found.map(\.0), roots: method == .trash ? paths : paths, effect: rule.effect)
      item.tag = rule.tag
      item.caution = ["Permanent", "Needs reinstall", "Check first"].contains(rule.tag)
      item.recommended = rule.recommended
      item.apps = rule.apps
      item.parts = found.count > 1
        ? found.map { Part($0.0.dropFirst(base.count + 1).split(separator: "/").suffix(2).joined(separator: "/"), $0.1.bytes) }.top()
        : found[0].1.children.map { Part($0.name, $0.bytes) }.top(total: bytes)
      if denied && bytes == 0 {
        item.locked = "Needs access"
        item.lockReason = "macOS keeps this folder private. To include it, turn Endod on in System Settings, Privacy & Security, Full Disk Access."
      } else if let running = Safety.running(rule.apps) {
        item.tag = "Open now"
        item.caution = true
        item.recommended = false
        item.effect += " Endod skips it while \(running) is open."
      }
      items.append(item)
    }
    items += otherCaches(scan, claimed, base)
    items += simulators()
    if base == home, let snapshots = snapshots() { items.append(snapshots) }
    return items
  }

  /// Every other app's folder in Caches, one line each. Never selected for the user.
  private static func otherCaches(_ scan: ScanResult, _ claimed: Set<String>, _ base: String) -> [Item] {
    guard let caches = scan.dir(base + "/Library/Caches") else { return [] }
    return caches.children.compactMap { dir in
      let path = dir.path
      guard dir.bytes > 30_000_000, !dir.name.hasPrefix("com.apple."), dir.name.contains(".") || dir.name.first?.isUppercase == true,
        !claimed.contains(where: { $0 == path || $0.hasPrefix(path + "/") })
      else { return nil }
      let id = dir.name.replacingOccurrences(of: ".ShipIt", with: "")
      let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
      let name = url.map { $0.deletingPathExtension().lastPathComponent } ?? dir.name
      var item = Item(id: "cache:" + dir.name, section: .caches, group: "app", name: dir.name.hasSuffix(".ShipIt") ? name + " updates" : name, detail: url == nil ? "App not found on this Mac" : dir.name, bytes: dir.bytes, method: .delete, paths: [path], roots: [path], effect: "Files in this folder are meant to be rebuilt by the app. Endod has no specific knowledge of this one, so it isn't selected for you.")
      item.apps = url == nil ? [] : [id]
      item.parts = dir.children.map { Part($0.name, $0.bytes) }.top(total: dir.bytes)
      if let running = Safety.running(item.apps) { item.tag = "Open now"; item.caution = true; item.recommended = false; item.effect += " Endod skips it while \(running) is open." }
      return item
    }
  }

  private static func oldLogBytes(_ path: String) -> Int64 {
    let limit = Date().timeIntervalSince1970 - 7 * 86400
    var total: Int64 = 0
    let files = FileManager.default.enumerator(at: URL(fileURLWithPath: path), includingPropertiesForKeys: [.contentModificationDateKey, .totalFileAllocatedSizeKey, .isRegularFileKey])
    while let url = files?.nextObject() as? URL {
      guard let v = try? url.resourceValues(forKeys: [.contentModificationDateKey, .totalFileAllocatedSizeKey, .isRegularFileKey]), v.isRegularFile == true,
        let date = v.contentModificationDate, date.timeIntervalSince1970 < limit else { continue }
      total += Int64(v.totalFileAllocatedSize ?? 0)
    }
    return total
  }

  /// Simulators whose iOS version is no longer installed.
  private static func simulators() -> [Item] {
    let devices = home + "/Library/Developer/CoreSimulator/Devices"
    guard FileManager.default.fileExists(atPath: devices), access("/Applications/Xcode.app", F_OK) == 0 else { return [] }
    let answer = Shell.run("/usr/bin/xcrun", ["simctl", "list", "devices", "unavailable", "--json"], limit: 20)
    guard answer.ok, let start = answer.output.firstIndex(of: "{"),
      let json = try? JSONSerialization.jsonObject(with: Data(answer.output[start...].utf8)) as? [String: Any],
      let groups = json["devices"] as? [String: [[String: Any]]]
    else { return [] }
    let parts = groups.values.flatMap { $0 }.compactMap { d -> Part? in
      guard let id = d["udid"] as? String, let name = d["name"] as? String else { return nil }
      return Part(name, DiskScanner().scan(devices + "/" + id).root.bytes)
    }
    guard !parts.isEmpty else { return [] }
    var item = Item(id: "simulators", section: .caches, group: "xcode", name: "Unavailable simulators", detail: plural(parts.count, "simulator"), bytes: parts.reduce(0) { $0 + $1.bytes }, method: .tool("xcrun", ["simctl", "delete", "unavailable"]), paths: [devices], roots: [devices], effect: "No installed version of Xcode can run these. Simulators you can use stay.")
    item.recommended = true
    item.parts = parts.top()
    return [item]
  }

  static func snapshotDates() -> [String] {
    Shell.run("/usr/bin/tmutil", ["listlocalsnapshotdates", "/"], limit: 10).output
      .split(separator: "\n").map(String.init).filter { $0.range(of: #"^\d{4}-\d{2}-\d{2}-\d{6}$"#, options: .regularExpression) != nil }
  }
  private static func snapshots() -> Item? {
    let dates = snapshotDates()
    guard !dates.isEmpty else { return nil }
    var item = Item(id: "snapshots", section: .caches, group: "system", name: "Time Machine snapshots", detail: plural(dates.count, "local snapshot"), bytes: 1, method: .snapshots, paths: [], roots: [], effect: "Your backup disk isn't touched. You can no longer restore files from these moments. macOS doesn't say how big snapshots are, so the receipt shows the space that came back.")
    item.tag = "Size unknown"
    return item
  }
}

extension Array where Element == Part {
  /// The largest parts, with what remains named as smaller items.
  func top(_ n: Int = 6, total: Int64? = nil) -> [Part] {
    let sorted = filter { $0.bytes > 0 }.sorted { $0.bytes > $1.bytes }
    let first = Array(sorted.prefix(n))
    let rest = (total ?? sorted.reduce(0) { $0 + $1.bytes }) - first.reduce(0) { $0 + $1.bytes }
    let others = sorted.count - first.count
    guard rest > 1_000_000 else { return first }
    return first + [Part(others > 0 ? plural(others, "smaller folder") + " and loose files" : "Loose files", rest)]
  }
}
