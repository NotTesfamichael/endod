import EndodCore
import MetalKit
import SwiftUI

/// A group of soap bubbles that float, wobble, move away from the pointer, and pop.
@MainActor final class Soap {
  struct Spec: Equatable {
    enum Kind: Float { case folder = 0, file = 1, locked = 2 }
    let id: String
    var x, y, r: Double
    var kind = Kind.folder
    /// How full of gold it is, from 0 to 1.
    var gold = 0.0
    var title = "", note = ""
  }
  struct Bubble {
    var spec: Spec
    var x, y: Double
    var vx = 0.0, vy = 0.0, r = 0.0, vr = 0.0, jx = 0.0, jy = 0.0, gold = 0.0, alpha = 1.0
    var delay = 0.0
    var seed: Double
    /// 0 is whole, 1 is gone.
    var pop = -1.0
    var leaving = false
  }
  static let popTime = 0.85
  private(set) var bubbles: [Bubble] = []
  private(set) var time = 0.0
  private var last: CFTimeInterval = 0
  var pointer: CGPoint?
  var hover: String?
  private var key = ""

  /// Shows these bubbles. Missing ones pop when the group is the same, and drift away when it is a new one.
  func show(_ list: [Spec], key: String, from origin: CGPoint?, size: CGSize, moving: Bool) {
    let same = key == self.key
    self.key = key
    let wanted = Dictionary(list.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    if !moving {
      bubbles = list.map { Bubble(spec: $0, x: $0.x, y: $0.y, r: $0.r, gold: $0.gold, seed: seed($0.id)) }
      return
    }
    var known = Set<String>()
    for i in bubbles.indices {
      if let new = wanted[bubbles[i].spec.id], bubbles[i].pop < 0, !bubbles[i].leaving { bubbles[i].spec = new; known.insert(new.id) }
      else if bubbles[i].pop < 0 { if same { pop(i) } else { bubbles[i].leaving = true } }
    }
    let start = origin ?? CGPoint(x: size.width / 2, y: size.height / 2)
    for (i, s) in list.filter({ !known.contains($0.id) }).enumerated() {
      let far = 0.35 + 0.4 * seed(s.id)
      bubbles.append(Bubble(spec: s, x: start.x + (s.x - start.x) * far, y: start.y + (s.y - start.y) * far, delay: min(0.35, Double(i) * 0.012), seed: seed(s.id)))
    }
  }
  private func seed(_ id: String) -> Double { Double(id.utf8.reduce(UInt64(7)) { $0 &* 31 &+ UInt64($1) } % 1000) / 1000 }

  func hit(_ p: CGPoint) -> Spec? { bubbles.last { $0.pop < 0 && !$0.leaving && hypot($0.x - p.x, $0.y - p.y) < $0.r }?.spec }
  func place(_ id: String) -> CGPoint? { bubbles.first { $0.spec.id == id }.map { CGPoint(x: $0.x, y: $0.y) } }
  func pop(_ id: String) { if let i = bubbles.firstIndex(where: { $0.spec.id == id && $0.pop < 0 }) { pop(i) } }
  private func pop(_ i: Int) {
    bubbles[i].pop = 0
    let b = bubbles[i]
    // The neighbors feel it.
    for k in bubbles.indices where k != i {
      let dx = bubbles[k].x - b.x, dy = bubbles[k].y - b.y, d = max(1, hypot(dx, dy)), push = max(0, 1 - (d - b.r - bubbles[k].r) / 90) * 2.6
      bubbles[k].vx += dx / d * push; bubbles[k].vy += dy / d * push
    }
  }
  var calm: Bool { bubbles.allSatisfy { $0.pop < 0 && !$0.leaving && abs($0.vx) + abs($0.vy) < 0.12 && abs($0.r - $0.spec.r) < 0.5 } }

  func advance() {
    let now = CACurrentMediaTime()
    if last == 0 || now - last > 0.25 { last = now - 1.0 / 60 }
    while now - last >= 1.0 / 60 { last += 1.0 / 60; time += 1.0 / 60; step() }
  }
  private func step() {
    for i in bubbles.indices {
      var b = bubbles[i]
      if b.delay > 0 { b.delay -= 1.0 / 60; bubbles[i] = b; continue }
      if b.pop >= 0 { b.pop += 1 / (60 * Soap.popTime); bubbles[i] = b; continue }
      if b.leaving { b.alpha -= 0.07; b.y -= 1.2; b.r *= 0.985; bubbles[i] = b; continue }
      let float = min(3.5, b.r * 0.06), p = b.seed * 40
      let hx = b.spec.x + sin(time * 0.7 + p) * float, hy = b.spec.y + cos(time * 0.55 + p * 1.7) * float
      b.vx += (hx - b.x) * 0.018; b.vy += (hy - b.y) * 0.018
      if let m = pointer, hover != b.spec.id {
        let dx = b.x - m.x, dy = b.y - m.y, d = max(1, hypot(dx, dy)), near = 1 - (d - b.r) / 46
        if near > 0 { b.vx += dx / d * near * 0.5; b.vy += dy / d * near * 0.5 }
      }
      b.vx *= 0.9; b.vy *= 0.9
      b.x += b.vx; b.y += b.vy
      let size = b.spec.r * (hover == b.spec.id ? 1.06 : 1)
      b.vr = (b.vr + (size - b.r) * 0.05) * 0.84
      b.r = max(0.1, b.r + b.vr)
      b.jx += (b.vx * 0.035 - b.jx) * 0.12; b.jy += (b.vy * 0.035 - b.jy) * 0.12
      b.gold += (b.spec.gold - b.gold) * 0.07
      bubbles[i] = b
    }
    bubbles.removeAll { $0.pop >= 1 || $0.alpha <= 0 }
  }
}

/// The dark stage with bubbles on it, and their names.
struct BubbleStage: View {
  let soap: Soap
  let specs: [Soap.Spec]
  let key: String
  var origin: CGPoint?
  var images: [String: NSImage] = [:]
  var tap: ((Soap.Spec) -> Void)?
  @Environment(\.moving) private var moving
  @State private var over: Soap.Spec?

  var body: some View {
    GeometryReader { g in
      ZStack(alignment: .bottomLeading) {
        LinearGradient(colors: [oklch(0.25, 0.06, 295), oklch(0.15, 0.035, 280)], startPoint: .topLeading, endPoint: .bottomTrailing)
        SoapView(soap: soap, moving: moving, stamp: specs)
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: !moving)) { _ in
          Canvas { c, _ in
            for b in soap.bubbles where b.r > 12 {
              let show = b.pop >= 0 ? max(0, 1 - b.pop * 5) : b.alpha * min(1, b.r / max(1, b.spec.r))
              c.opacity = show
              if let image = images[b.spec.id] {
                let s = b.r * 1.05
                c.draw(Image(nsImage: image), in: CGRect(x: b.x - s / 2, y: b.y - s / 2, width: s, height: s))
              } else if b.r > 27 {
                let big = b.r > 44, ink = b.gold > 0.6 ? Color.black : .white
                var name = c.resolve(Text(short(b.spec.title, b.r)).font(.system(size: big ? 13 : 11, weight: .semibold)).foregroundStyle(ink))
                name.shading = .color(ink)
                c.draw(name, at: CGPoint(x: b.x, y: b.y - (big ? 8 : 6)))
                c.draw(Text(b.spec.note).font(.system(size: big ? 12 : 10)).foregroundStyle(ink.opacity(0.85)), at: CGPoint(x: b.x, y: b.y + (big ? 9 : 7)))
              }
            }
          }
        }.allowsHitTesting(false)
        if let over, tap != nil {
          Text("\(over.title)  \(over.note)").font(.system(size: 12, weight: .medium)).foregroundStyle(.white).lineLimit(1).truncationMode(.middle)
            .padding(.horizontal, 12).frame(height: 28).background(.black.opacity(0.45), in: .capsule).padding(12).allowsHitTesting(false)
        }
      }
      .contentShape(.rect)
      .onContinuousHover { phase in
        if case .active(let p) = phase { soap.pointer = p; let hit = soap.hit(p); soap.hover = tap == nil ? nil : hit?.id; if hit != over { over = hit } }
        else { soap.pointer = nil; soap.hover = nil; over = nil }
      }
      .onTapGesture { p in if let hit = soap.hit(p) { tap?(hit) } }
      .pointer(over != nil && tap != nil ? .hand : .arrow)
      .onChange(of: key) { over = nil; soap.hover = nil }
      .onChange(of: specs, initial: true) { soap.show(specs, key: key, from: origin, size: g.size, moving: moving) }
    }
    .clipShape(.rect(cornerRadius: 20, style: .continuous)).accessibilityHidden(true)
  }
  private func short(_ s: String, _ r: Double) -> String {
    let room = max(4, Int(r * 2 * 0.82 / 7))
    return s.count <= room ? s : String(s.prefix(room - 1)) + "…"
  }
}

private struct SoapView: NSViewRepresentable {
  let soap: Soap
  let moving: Bool
  let stamp: [Soap.Spec]
  func makeCoordinator() -> Painter { Painter(soap) }
  func makeNSView(context: Context) -> MTKView {
    let view = MTKView(frame: .zero, device: PoolView.Renderer.device)
    view.delegate = context.coordinator
    view.layer?.isOpaque = false
    view.clearColor = MTLClearColorMake(0, 0, 0, 0)
    view.colorPixelFormat = .bgra8Unorm
    view.preferredFramesPerSecond = 60
    return view
  }
  func updateNSView(_ view: MTKView, context: Context) {
    view.isPaused = !moving
    view.enableSetNeedsDisplay = !moving
    if !moving { DispatchQueue.main.async { view.needsDisplay = true } }
  }

  @MainActor final class Painter: NSObject, MTKViewDelegate {
    struct Shape { var a: SIMD4<Float>, b: SIMD4<Float>, c: SIMD4<Float> }
    static let pipeline: Task<MTLRenderPipelineState?, Never> = Task.detached(priority: .userInitiated) {
      guard let device = MTLCreateSystemDefaultDevice() else { return nil }
      do {
        let library = try await device.makeLibrary(source: shader, options: nil)
        let d = MTLRenderPipelineDescriptor()
        d.vertexFunction = library.makeFunction(name: "place"); d.fragmentFunction = library.makeFunction(name: "soap")
        let c = d.colorAttachments[0]!
        c.pixelFormat = .bgra8Unorm
        c.isBlendingEnabled = true
        c.sourceRGBBlendFactor = .one; c.sourceAlphaBlendFactor = .one
        c.destinationRGBBlendFactor = .oneMinusSourceAlpha; c.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        return try await device.makeRenderPipelineState(descriptor: d)
      } catch { NSLog("Endod bubbles: \(error)"); return nil }
    }
    private let soap: Soap
    private let queue = PoolView.Renderer.device?.makeCommandQueue()
    private var state: MTLRenderPipelineState?
    init(_ soap: Soap) { self.soap = soap; super.init(); Task { state = await Painter.pipeline.value } }
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
    func draw(in view: MTKView) {
      if !view.isPaused { soap.advance() }
      let rate = soap.calm ? 30 : 60
      if view.preferredFramesPerSecond != rate { view.preferredFramesPerSecond = rate }
      let size = view.bounds.size
      guard size.width > 1, let state, let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable,
        let buffer = queue?.makeCommandBuffer(), let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
      var shapes = soap.bubbles.prefix(64).filter { $0.delay <= 0 }.map { b in
        Shape(a: [Float(b.x), Float(b.y), Float(b.r), Float(b.seed * 40)], b: [b.spec.kind.rawValue, Float(b.gold), Float(b.pop), Float(b.alpha)], c: [Float(b.jx), Float(b.jy), soap.hover == b.spec.id ? 1 : 0, 0])
      }
      if !shapes.isEmpty {
        var u = SIMD4<Float>(Float(size.width), Float(size.height), Float(soap.time.truncatingRemainder(dividingBy: 3600)), 0)
        encoder.setRenderPipelineState(state)
        encoder.setVertexBytes(&u, length: 16, index: 0); encoder.setVertexBytes(&shapes, length: shapes.count * MemoryLayout<Shape>.stride, index: 1)
        encoder.setFragmentBytes(&u, length: 16, index: 0)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: shapes.count)
      }
      encoder.endEncoding(); buffer.present(drawable); buffer.commit()
    }
  }

  static let shader = """
    #include <metal_stdlib>
    using namespace metal;
    struct Shape { float4 a, b, c; };
    struct Out { float4 at [[position]]; float2 q; float seed [[flat]]; float4 b [[flat]]; float4 c [[flat]]; float r [[flat]]; };
    vertex Out place(uint v [[vertex_id]], uint i [[instance_id]], constant float4 &u [[buffer(0)]], constant Shape *s [[buffer(1)]]) {
      float2 k = (float2(v & 1, v >> 1) * 2 - 1) * 1.65;
      float2 p = s[i].a.xy + k * s[i].a.z;
      Out o; o.at = float4(p.x / u.x * 2 - 1, 1 - p.y / u.y * 2, 0, 1); o.q = k; o.seed = s[i].a.w; o.b = s[i].b; o.c = s[i].c; o.r = s[i].a.z; return o;
    }
    static float rnd(float i) { return fract(sin(i * 127.1 + 11.7) * 43758.5453); }
    static void over(thread float4 &c, float3 rgb, float a) { a = saturate(a); c = float4(rgb * a, a) + c * (1 - a); }
    static void shine(thread float4 &c, float3 rgb, float a) { c.rgb += rgb * saturate(a); c.a = saturate(c.a + saturate(a) * 0.6); }
    // The colors a thin film of soap makes, kept between blue, violet and pink with a little green.
    static float3 film(float a, float d, float t, float seed) {
      float k = a / 6.2832 + 0.06 * sin(a * 3 + t * 0.5 + seed) + 0.05 * sin(d * 9 - t * 0.7 + seed) + t * 0.012;
      float3 s[6] = { float3(.98,.20,.86), float3(.55,.16,1.), float3(.16,.85,.80), float3(.60,.14,.95), float3(.92,.20,.42), float3(.15,.50,1.) };
      float f = fract(k) * 6; int i = int(f); float m = smoothstep(0.0, 1.0, f - i);
      return mix(s[i % 6], s[(i + 1) % 6], m);
    }
    fragment float4 soap(Out in [[stage_in]], constant float4 &u [[buffer(0)]]) {
      float t = u.z, seed = in.seed, pop = in.b.z, pr = saturate(pop);
      bool popping = pop >= 0;
      float2 q = in.q;
      float s = length(in.c.xy);
      if (s > 0.001) { float2 n = in.c.xy / s; float al = dot(q, n); s = min(s, 0.11); q = n * al / (1 + s) + (q - n * al) * (1 + s * 0.6); }
      float grow = 1 + 0.2 * (1 - pow(1 - pr, 3.0));
      float2 g = q / grow;
      float a = atan2(g.y, g.x), amp = 1 + pr * 5;
      float wob = amp * (0.011 * sin(a * 3 + t * 1.3 + seed) + 0.008 * sin(a * 5 - t * 1.7 + seed * 2) + 0.012 * sin(a * 2 + t * 0.9 + seed));
      float d = length(g) / (1 + wob), px = 1.2 / in.r;
      float inside = smoothstep(1 + px, 1 - px, d);
      float4 c = float4(0);
      float grey = in.b.x > 1.5 ? 0.85 : 0.0;
      float3 color = film(a, d, t, seed), inner = film(a + 2.2, d * 0.7, -t * 0.8, seed + 3);
      float lum = dot(color, float3(.3, .5, .2)); color = mix(color, float3(lum * 0.9 + 0.12), grey); inner = mix(inner, float3(0.4), grey);
      if (inside > 0) {
        float3 body = in.b.x > 0.5 ? float3(.10, .16, .30) : float3(.13, .07, .33);
        body = mix(body, float3(.16), grey);
        over(c, body * (1.25 - 0.5 * d), 0.5);
        over(c, inner, 0.10 + 0.16 * smoothstep(0.2, 1.0, d));
        if (in.b.y > 0.01) {
          float y = 1.06 - 2.12 * in.b.y + 0.05 * sin(g.x * 5 + t * 2 + seed) + 0.03 * sin(g.x * 9 - t * 1.4);
          over(c, mix(float3(1, .80, .25), float3(1, .58, .10), saturate((g.y - y) * 0.7)), smoothstep(y - px, y + px, g.y) * 0.96);
        }
        // Color gathers at the edge, where you look through more film.
        shine(c, color, 0.85 * pow(d, 7.0));
        shine(c, mix(color, float3(1), 0.35), 0.8 * exp(-pow((d - 0.955) / 0.022, 2.0)));
        // A window reflected at the top left, the floor at the bottom, and two small lights.
        float w = smoothstep(0.60, 0.66, d) * smoothstep(0.90, 0.84, d) * smoothstep(0.62, 0.5, abs(a + 2.45)) * smoothstep(0.02, 0.05, abs(a + 2.5));
        shine(c, mix(float3(.30, .62, 1.), float3(.6), grey), 0.42 * w);
        float low = smoothstep(0.0, 0.05, length(g - float2(0.06, -0.42)) - 1.12) * smoothstep(0.94, 0.9, d);
        shine(c, mix(float3(.80, .66, 1.), float3(.7), grey), 0.16 * low);
        shine(c, float3(1), smoothstep(0.055, 0.03, length((g - float2(-0.46, -0.52)) * float2x2(.8, -.6, .6, .8) * float2(0.6, 1.2))));
        shine(c, float3(1), 0.9 * smoothstep(0.03, 0.012, length(g - float2(0.62, 0.56))));
        shine(c, float3(1), in.c.z * 0.06);
        float keep = inside;
        if (popping) {
          // Holes open in the film and run into each other.
          float hole = 10;
          for (int i = 0; i < 5; i++) {
            float2 h = 0.5 * float2(rnd(i + seed) - 0.5, rnd(i + seed + 9) - 0.5) * 1.5, e = g - h;
            float grown = smoothstep(i * 0.05, 0.62, pr) * (1.15 + 0.2 * rnd(i + 20));
            hole = min(hole, length(e) - grown - 0.07 * grown * sin(atan2(e.y, e.x) * 5 + seed + i * 2));
          }
          float film = smoothstep(-px, px, hole);
          // The ring lasts a little longer, then breaks into pieces.
          float torn = sin(a * 5 + seed) + sin(a * 9 - seed * 2) + 0.8 * sin(a * 2 + seed * 3);
          float ring = smoothstep(0.86, 0.93, d) * smoothstep(0.1, -0.1, torn - mix(3.4, -3.2, saturate((pr - 0.3) / 0.55)));
          shine(c, mix(color, float3(1), 0.5), 0.9 * exp(-pow(hole / 0.03, 2.0)) * film);
          keep *= max(film, ring);
        }
        c *= keep;
      }
      if (popping) {
        for (int i = 0; i < 16; i++) {
          float k = seed + i * 3.7, ang = rnd(k) * 6.2832, far = 0.35 + 0.6 * rnd(k + 1) + pr * (0.25 + 0.45 * rnd(k + 2));
          float2 at = float2(cos(ang), sin(ang)) * far + float2(0, pr * pr * 0.22), e = in.q - at;
          float size = (0.03 + 0.075 * pow(rnd(k + 3), 2.0)) * smoothstep(0.08, 0.25, pr) * (1 - 0.75 * pr);
          float2 n = float2(cos(ang + 1.2), sin(ang + 1.2)); float al = dot(e, n); e = n * al * 0.7 + (e - n * al) * 1.25;
          float dd = length(e) / max(size, 0.001);
          if (dd < 1.15) {
            float m = smoothstep(1.1, 0.95, dd);
            float4 drop = float4(0);
            over(drop, float3(.30, .12, .80), 0.8);
            shine(drop, film(ang + 1, dd, t, seed), 0.9 * pow(dd, 3.0));
            shine(drop, float3(1), smoothstep(0.3, 0.15, length(e / size - float2(-0.3, -0.35))));
            drop *= m; c = drop + c * (1 - drop.a);
          }
        }
        c *= 1 - smoothstep(0.78, 1.0, pr);
      }
      return c * in.b.w;
    }
    """
}
