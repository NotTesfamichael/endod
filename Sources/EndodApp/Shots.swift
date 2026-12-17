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
