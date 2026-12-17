#if SHOTS
import AppKit
import EndodCore
import SwiftUI

/// Walks through the app and saves pictures of its own window. Only in test builds:
/// swift build -Xswiftc -DSHOTS, then set ENDOD_SHOTS to a folder. Never turns dry run off.
@MainActor enum Shots {
  static func run(_ model: Model) {
    guard let folder = ProcessInfo.processInfo.environment["ENDOD_SHOTS"] else { return }
    typealias Capture = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
    let capture = unsafeBitCast(dlsym(dlopen(nil, RTLD_NOW), "CGWindowListCreateImage"), to: Capture.self)
    func snap(_ name: String) {
      guard let w = NSApp.windows.first(where: { $0.isVisible && $0.frame.width > 600 }), let image = capture(.null, 8, UInt32(w.windowNumber), 1 | 16)?.takeRetainedValue() else { print("no picture", name); return }
      try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: folder + "/" + name + ".png"))
    }
    func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
    Task {
      model.dry = true
      if ProcessInfo.processInfo.environment["ENDOD_SHORT"] != nil {
        await wait(1); model.scan()
        while model.phase != .done || model.findings?.pending.isEmpty == false { await wait(0.2) }
        model.selected = []; model.go(.overview); await wait(1.5); snap("a0-clean")
        model.go(.map); await wait(2.2); snap("b0-map")
        let c = NSCursor.currentSystem; print("pointer:", c?.image.size ?? .zero, "hot spot", c?.hotSpot ?? .zero, "over bubble:", model.soap.hover ?? "none")
        let first = model.map().0[2]
        for (i, t) in [0.08, 0.1, 0.1, 0.12, 0.12, 0.15].enumerated() { if i == 0 { model.soap.pop(first.path) }; await wait(t); snap("b\(i + 1)-pop") }
        model.mapPath = home + "/Downloads"; await wait(0.25); snap("c0-enter"); await wait(1.6)
        if let x = model.map().1.first(where: \.selectable) { model.toggle(x) }; await wait(1.2); snap("c1-gold"); model.selected = []
        model.go(.projects); await wait(0.8); model.selected = Set(model.projects.map(\.id)); model.summarize(); await wait(1.2); snap("d0-selection"); model.selected = []; model.summarize()
        model.go(.apps); await wait(1.2); snap("e0-apps")
        if let x = model.items(.apps).first(where: { $0.name == "DBeaver" }) ?? model.items(.apps).first { model.show(.item(x.id)); await wait(1); snap("e1-app"); print("pointer on apps:", NSCursor.currentSystem?.image.size ?? .zero); model.review([model.chosen(x)]); await wait(0.8); snap("e2-ask"); model.sheet = nil }
        let many = model.items(.apps).filter { $0.group == "installed" && $0.selectable }.prefix(5)
        var job = Model.Job(items: Array(many)); job.dry = false; job.step = "Moving to the Trash"; model.job = job; model.sheet = .cleaning; await wait(1.8)
        model.job?.lines.append(.init(id: many.first!.id, name: many.first!.name, bytes: many.first!.bytes, outcome: .done("Uninstalled, 6 items in the Trash"), trashed: true)); await wait(0.4); snap("e3-uninstalling"); model.sheet = nil
        model.appTab = "left"; model.info = nil; await wait(1); snap("e4-left")
        UserDefaults.standard.set("dark", forKey: "look"); model.go(.map); await wait(2); snap("f0-dark"); UserDefaults.standard.set("light", forKey: "look")
        // A change made outside, in a folder of its own.
        let test = home + "/EndodLiveTest"
        try? FileManager.default.createDirectory(atPath: test + "/app/node_modules/x", withIntermediateDirectories: true)
        for n in ["package.json", "package-lock.json"] { try? Data("{}".utf8).write(to: URL(fileURLWithPath: test + "/app/" + n)) }
        try? Data(count: 4_000_000).write(to: URL(fileURLWithPath: test + "/app/node_modules/x/big"))
        @MainActor func seen() -> Bool { model.items(.projects).contains { $0.paths[0].hasPrefix(test) } }
        var t = Date(); while !seen(), Date().timeIntervalSince(t) < 15 { await wait(0.1) }
        print("new project seen:", seen(), String(format: "%.1f s", Date().timeIntervalSince(t)))
        try? FileManager.default.removeItem(atPath: test + "/app/node_modules")
        t = Date(); while seen(), Date().timeIntervalSince(t) < 15 { await wait(0.1) }
        print("deleted project gone:", !seen(), String(format: "%.1f s", Date().timeIntervalSince(t)))
        try? FileManager.default.removeItem(atPath: test)
        print("done"); NSApp.terminate(nil); return
      }
      await wait(2.5); snap("01-idle")
      model.scan(); await wait(3); snap("02-scan")
      while model.phase != .done { await wait(0.2) }
      await wait(1.5); snap("03-done")
      while model.findings?.pending.isEmpty == false { await wait(0.2) }
      model.go(.caches); await wait(0.18); snap("04-grow"); await wait(1.2); snap("05-caches")
      if let i = model.items(.caches).first(where: { $0.selectable }) { model.show(.item(i.id)) }; await wait(1); snap("06-caches-open"); model.info = nil
      model.go(.projects); await wait(1); snap("07-projects")
      if let i = model.projects.first { model.show(.item(i.id)) }; await wait(1); snap("08-project-open"); model.info = nil
      model.go(.files); await wait(1); snap("09-files")
      model.go(.map); await wait(1.2); snap("10-map"); model.mapPath = home + "/Library"; await wait(1.2); snap("11-map-in"); model.mapPath = home + "/.lima/proxmox"; await wait(1.2); snap("11b-map-files")
      model.go(.apps); await wait(1.2); snap("12-apps")
      model.go(.ai); await wait(1); snap("13-ai"); model.show(.ai("mail")); await wait(0.8); snap("14-ai-open"); model.turnOffAI(); await wait(0.6); snap("15-ai-dry"); model.aiDraft = []; model.toast = nil; model.info = nil
      model.go(.startup); await wait(1); snap("16-startup"); if let g = model.groups.max(by: { $0.jobs.count < $1.jobs.count }) { model.show(.startup(g.id)) }; await wait(0.8); snap("17-startup-open"); model.info = nil
      model.go(.guardian); await wait(1); snap("18-guard")
      model.go(.tweaks); await wait(1); snap("19-tweaks"); model.show(.tweak("build-times")); await wait(0.8); snap("20-tweak-open"); model.info = nil
      model.go(.autopilot); await wait(1); model.show(.autopilot(.sweep)); await wait(0.8); snap("21-autopilot"); model.info = nil
      model.go(.history); await wait(1); snap("22-history")
      model.go(.caches); await wait(0.6); model.review(); await wait(0.8); snap("23-review")
      let picked = model.picked
      // Only a picture: the window in the middle of a clean, with nothing running behind it.
      model.dry = false
      var job = Model.Job(items: model.items(.caches).filter { $0.bytes > 30_000_000 }.sorted { $0.bytes > $1.bytes })
      job.lines = job.items.prefix(4).enumerated().map { i, x in .init(id: x.id, name: x.name, bytes: x.bytes, outcome: i == 2 ? .skipped("Brave is open") : .done("Deleted"), trashed: false) }
      job.step = "Deleting files"; job.live = 400_000_000; model.job = job; model.sheet = .cleaning
      await wait(2); snap("24-cleaning"); model.dry = true; model.sheet = nil; await wait(0.5)
      model.clean(picked); await wait(0.4); snap("24b-checking")
      while true { if case .receipt = model.sheet { break }; await wait(0.2) }
      await wait(0.8); snap("25-receipt"); model.sheet = nil
      model.searching = true; await wait(0.6); snap("26-search"); model.searching = false
      UserDefaults.standard.set("dark", forKey: "look"); model.go(.overview); await wait(1.5); snap("27-dark"); model.go(.projects); await wait(1); snap("28-dark-projects")
      UserDefaults.standard.set("light", forKey: "look")
      model.go(.overview); await wait(1.5); snap("29-small")
      model.go(.ai); model.show(.ai("mail")); model.turnOffAI(); await wait(1.2); snap("30-small-ai")
      model.info = nil; model.go(.map); await wait(1.2); snap("31-small-map")
      model.go(.caches); model.info = model.items(.caches).first.map { .item($0.id) }; await wait(1.2); snap("32-caches-open")
      if let w = NSApp.windows.first(where: { $0.isVisible && $0.frame.width > 600 }) { print(w.frame.size, "resizable:", w.styleMask.contains(.resizable), "min", w.contentMinSize, "max", w.contentMaxSize) }
      print("done"); NSApp.terminate(nil)
    }
  }
}
#endif
