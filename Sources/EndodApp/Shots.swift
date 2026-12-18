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
      print("look:", Play.shared.look.rawValue)
      let big = NSImage(size: NSSize(width: 112, height: 112), flipped: false) { r in Pointer.hand().draw(in: r); return true }
      if let t = big.tiffRepresentation, let b = NSBitmapImageRep(data: t) { try? b.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: folder + "/hand.png")) }
      await wait(1.5); snap("00-welcome")
      for k in 1..<6 { Welcome.go(k); await wait(0.5); snap("00-welcome-\(k + 1)") }
      UserDefaults.standard.set(true, forKey: "welcomed"); await wait(0.6); snap("00-start")
      model.scan(); await wait(1.2); snap("01-scanning")
      await wait(2); snap("01b-knitting"); await wait(2.5); snap("01c-knitting")
      while model.phase != .done { await wait(0.1) }
      await wait(0.6); snap("01d-arrived"); await wait(0.8); snap("01e-arriving")
      while model.findings?.pending.isEmpty == false { await wait(0.2) }
      await wait(0.5); snap("01f-apps")
      // ENDOD_SHOTS_ONLY=stress: rough use for a while, measuring freezes and memory, then quit. Dry run stays on.
      if ProcessInfo.processInfo.environment["ENDOD_SHOTS_ONLY"] == "pages" {
        setvbuf(stdout, nil, _IOLBF, 0); print("pages ready")
        let all = Page.allCases; let end = Date().addingTimeInterval(25)
        var k = 0; while Date() < end { model.go(all[k % all.count]); k += 1; await wait(0.15) }
        NSApp.terminate(nil)
      }
      if ProcessInfo.processInfo.environment["ENDOD_SHOTS_ONLY"] == "many" {
        setvbuf(stdout, nil, _IOLBF, 0)
        let many = (0..<3000).map { k in Bit(Spec(id: "s\(k)", name: "file-\(k).mov", sub: "", gb: Double(k % 97) + 0.5)) }
        let ctx = CGContext(data: nil, width: 2400, height: 1520, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.scaleBy(x: 2, y: 2); print("many ready")
        let end = Date().addingTimeInterval(20)
        var frames = 0
        while Date() < end { ctx.saveGState(); Scenes.pageSpace(ctx); Looks.draw(ctx, .files, many, Play.shared, Page.files.dress, Play.shared.t); Looks.drawLabels(ctx); ctx.restoreGState(); frames += 1 }
        print(String(format: "3000 things: %.2f ms a frame", 20000 / Double(frames)))
        NSApp.terminate(nil)
      }
      if ProcessInfo.processInfo.environment["ENDOD_SHOTS_ONLY"] == "stress" { await stress(model); NSApp.terminate(nil) }
      // ENDOD_SHOTS_ONLY=uninstall: just the uninstall question, then quit.
      if ProcessInfo.processInfo.environment["ENDOD_SHOTS_ONLY"] == "uninstall" {
        model.go(.apps); await wait(1.2)
        let apps = model.appList.map(model.chosen)
        print("apps:", apps.count, "that uninstall:", apps.filter(\.removesApp).count, "sheet:", model.sheet == nil ? "none" : "open")
        if let i = apps.first(where: \.removesApp) { model.review([i]); await wait(1.6); snap("21b-uninstall") }
        NSApp.terminate(nil)
      }
      // ENDOD_SHOTS_ONLY=blocks: every page in Blocks, then quit. The look goes back as it was.
      if ProcessInfo.processInfo.environment["ENDOD_SHOTS_ONLY"] == "blocks" {
        let was = Play.shared.look; Play.shared.look = .blocks
        for p in Page.allCases.dropFirst() { model.go(p); await wait(1.5); snap("blocks-\(p.rawValue)") }
        // "More" shows the next group, then leads back.
        for look in Look.allCases {
          Play.shared.look = look; model.go(.overview); await wait(0.5); model.go(.caches); await wait(1.5); snap("more-\(look.rawValue)-0")
          for n in 1...3 { Looks.turn(.caches); await wait(1.2); snap("more-\(look.rawValue)-\(n)") }
        }
        Play.shared.look = was; NSApp.terminate(nil)
      }
      await wait(3); snap("02-overview")
      // Measures how smoothly the stage draws.
      let t0 = Play.shared.tick; await wait(2); print("frames per second:", Double(Play.shared.tick - t0) / 2)
      for (n, p) in Page.allCases.dropFirst().enumerated() {
        model.go(p); await wait(0.45); snap(String(format: "%02d-%@-card", n + 3, p.rawValue)); await wait(3.2); snap(String(format: "%02d-%@", n + 3, p.rawValue))
      }
      model.go(.caches); await wait(1)
      // How long one frame of Bubbles and Blocks takes to draw, shapes and words, off screen.
      for look in Look.allCases {
        let was = Play.shared.look; Play.shared.look = look
        let ctx = CGContext(data: nil, width: 2400, height: 1520, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.scaleBy(x: 2, y: 2)
        let list = Play.shared.lastList
        var shapes = 0.0, words = 0.0
        for k in 0..<200 {
          Play.shared.t += 1.0 / 60
          let a = Date()
          ctx.saveGState(); Scenes.pageSpace(ctx); Looks.draw(ctx, .caches, list, Play.shared, Page.caches.dress, Play.shared.t + Double(k) / 60); ctx.restoreGState()
          let b = Date()
          ctx.saveGState(); Scenes.pageSpace(ctx); Looks.drawLabels(ctx); ctx.restoreGState()
          shapes += b.timeIntervalSince(a); words += Date().timeIntervalSince(b)
        }
        print("draw \(look.rawValue): shapes \(String(format: "%.2f", shapes / 200 * 1000)) ms, words \(String(format: "%.2f", words / 200 * 1000)) ms a frame, \(list.count) things")
        Play.shared.look = was
      }
      if let i = model.cacheList.first { model.show(.item(i.id)) }; await wait(1); snap("20-detail"); model.info = nil
      model.go(.apps); await wait(1.2)
      if let i = model.appList.first { model.show(.item(i.id)) }; await wait(1); snap("21-app"); model.info = nil
      // The uninstall question, only looked at: it closes without choosing.
      if let i = model.appList.map(model.chosen).first(where: \.removesApp) { model.review([i]); await wait(1.6); snap("21b-uninstall"); model.sheet = nil; await wait(0.3) }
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
      // The other look, for the pages that free space.
      let was = Play.shared.look
      Play.shared.look = was == .bubbles ? .blocks : .bubbles
      for p in Page.allCases.dropFirst() { model.go(p); await wait(1.2); snap("28-\(Play.shared.look.rawValue)-\(p.rawValue)") }
      Play.shared.look = was
      print("dry run still on:", model.dry)
      print("done"); NSApp.terminate(nil)
    }
  }

  /// How much memory the app holds, in MB, as Activity Monitor counts it.
  static func footprint() -> Double {
    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
    let kr = withUnsafeMutablePointer(to: &info) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) } }
    return kr == KERN_SUCCESS ? Double(info.phys_footprint) / 1e6 : -1
  }

  /// The longest the main thread was busy without answering, checked every 5 ms from another thread.
  final class Watch: @unchecked Sendable {
    private let lock = NSLock(); private var worst = 0.0, running = true
    init() {
      Thread.detachNewThread { [self] in
        while lock.withLock({ running }) {
          let t0 = Date(), done = DispatchSemaphore(value: 0)
          DispatchQueue.main.async { done.signal() }
          done.wait()
          let d = Date().timeIntervalSince(t0)
          lock.withLock { worst = max(worst, d) }
          Thread.sleep(forTimeInterval: 0.005)
        }
      }
    }
    func peek() -> Double { lock.withLock { worst * 1000 } }
    func take() -> Double { lock.withLock { let w = worst; worst = 0; return w * 1000 } }
    func stop() { lock.withLock { running = false } }
  }

  static func stress(_ model: Model) async {
    func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
    NSApp.activate(ignoringOtherApps: true)
    setvbuf(stdout, nil, _IOLBF, 0)
    // Keeps macOS from napping the app while it isn't in front, which would slow the test, not the app.
    let busy = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .latencyCritical], reason: "Stress test")
    defer { ProcessInfo.processInfo.endActivity(busy) }
    var rng = SystemRandomNumberGenerator()
    let watch = Watch(), pages = Page.allCases, wasLook = Play.shared.look, began = Date()
    print(String(format: "stress start: %.0f MB", footprint()))
    for look in Look.allCases {
      Play.shared.look = look
      for _ in 0..<2 {
        for p in pages { model.go(.overview); await wait(0.4); _ = watch.take(); model.go(p); await wait(0.5); let w = watch.take(); if w > 34 { print(String(format: "  open %@ (%@): %.0f ms", p.rawValue, look.rawValue, w)) } }
      }
    }

    for round in 1...4 {
      var pagesSeen = 0, drags = 0, picks = 0
      for step in 0..<300 {
        let roll = Int.random(in: 0..<100, using: &rng)
        if roll < 35 { model.go(pages.randomElement(using: &rng)!); pagesSeen += 1 }
        else if roll < 45 { Play.shared.look = Play.shared.look == .bubbles ? .blocks : .bubbles }
        else if roll < 65, let i = model.cacheList.randomElement(using: &rng) { model.toggle(i); picks += 1 }
        else if Looks.on(model.page), let b = Play.shared.lastList.filter({ $0.px != nil && $0.id != "more" }).randomElement(using: &rng), let x = b.px {
          Looks.pick(b, at: CGPoint(x: x, y: b.py), page: model.page)
          for _ in 0..<4 { Looks.move(to: CGPoint(x: Double.random(in: 600...1150, using: &rng), y: Double.random(in: 80...660, using: &rng))); await wait(0.016) }
          Looks.drop(at: CGPoint(x: Double.random(in: 600...1150, using: &rng), y: Double.random(in: 80...660, using: &rng))); drags += 1
        }
        if step == 150 && round == 2 { model.scan() }  // A rescan in the middle of all this.
        if step % 50 == 0 { print(String(format: "  round %d step %d phase %@ at %.1f s, worst %.0f ms so far", round, step, "\(model.phase)", Date().timeIntervalSince(began), watch.peek())) }
        await wait(Double.random(in: 0.01...0.06, using: &rng))
      }
      while model.phase != .done { await wait(0.1) }
      print(String(format: "  scan done at %.1f s", Date().timeIntervalSince(began)))
      await wait(1)
      print(String(format: "round %d: %d page changes, %d choices, %d drags, longest freeze %.0f ms, memory %.0f MB", round, pagesSeen, picks, drags, watch.take(), footprint()))
    }
    // Thousands of things with long names on one page.
    let many = (0..<3000).map { k in Bit(Spec(id: "s\(k)", name: "a-very-long-file-name-that-goes-on-and-on-\(k)-final-version-copy.mov", sub: "", gb: Double.random(in: 0.001...20, using: &rng))) }
    let ctx = CGContext(data: nil, width: 2400, height: 1520, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.scaleBy(x: 2, y: 2)
    for look in Look.allCases {
      Play.shared.look = look
      let start = Date()
      for k in 0..<60 {
        Play.shared.t += 1.0 / 60
        ctx.saveGState(); Scenes.pageSpace(ctx); Looks.draw(ctx, .files, many, Play.shared, Page.files.dress, Play.shared.t + Double(k) / 60); Looks.drawLabels(ctx); ctx.restoreGState()
      }
      print(String(format: "3000 things, %@: %.2f ms a frame (first frame lays them out)", look.rawValue, Date().timeIntervalSince(start) / 60 * 1000))
    }
    Play.shared.look = wasLook
    watch.stop()
    print(String(format: "stress done: %.0f MB, dry run still on: %@", footprint(), model.dry ? "true" : "false"))
  }
}
#endif
