#if SHOTS
import AppKit
import EndodCore
import SwiftUI

/// Walks through the app and saves pictures of its own window. Only in test builds:
/// swift build -Xswiftc -DSHOTS, then set ENDOD_SHOTS to a folder. Dry run stays on the whole time.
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
      let big = NSImage(size: NSSize(width: 112, height: 112), flipped: false) { r in Pointer.hand().draw(in: r); return true }
      if let t = big.tiffRepresentation, let b = NSBitmapImageRep(data: t) { try? b.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: folder + "/hand.png")) }
      await wait(1.5); snap("00-start")
      model.scan(); await wait(1.2); snap("01-scanning")
      await wait(2); snap("01b-knitting"); await wait(2.5); snap("01c-knitting")
      while model.phase != .done { await wait(0.1) }
      await wait(0.6); snap("01d-arrived"); await wait(0.8); snap("01e-arriving")
      while model.findings?.pending.isEmpty == false { await wait(0.2) }
      await wait(0.5); snap("01f-apps")
      await wait(3); snap("02-overview")
      // Measures how smoothly the stage draws.
      let t0 = Play.shared.tick; await wait(2); print("frames per second:", Double(Play.shared.tick - t0) / 2)
      for (n, p) in Page.allCases.dropFirst().enumerated() {
        model.go(p); await wait(0.45); snap(String(format: "%02d-%@-card", n + 3, p.rawValue)); await wait(3.2); snap(String(format: "%02d-%@", n + 3, p.rawValue))
      }
      model.go(.caches); await wait(1)
      if let i = model.cacheList.first { model.show(.item(i.id)) }; await wait(1); snap("20-detail"); model.info = nil
      model.go(.apps); await wait(1.2)
      if let i = model.appList.first { model.show(.item(i.id)) }; await wait(1); snap("21-app"); model.info = nil
      model.go(.map); await wait(1.2)
      if let d = model.map().0.first { act(model, Spec(id: "dir:" + d.path, name: d.name, act: .dir(d.path)), box: Play.shared.lastList.first { $0.id == "dir:" + d.path }?.box) }
      await wait(0.2); snap("22-map-zoom"); await wait(1.2); snap("23-map-in")
      model.go(.overview); await wait(1.5); model.go(.caches); await wait(0.3)
      model.review(model.picked); await wait(0.8); snap("24-review")
      if case .review(let items) = model.sheet { model.clean(items) } // Dry run: only checks.
      await wait(0.25); snap("25-checking")
      while true { if case .receipt = model.sheet { break }; await wait(0.2) }
      await wait(0.8); snap("26-receipt"); model.sheet = nil
      model.searching = true; await wait(0.6); snap("27-search"); model.searching = false
      print("dry run still on:", model.dry)
      print("done"); NSApp.terminate(nil)
    }
  }
}
#endif
