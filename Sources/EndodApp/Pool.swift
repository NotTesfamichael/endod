import MetalKit
import SwiftUI

/// The surface of the pool: a row of springs that react to the pointer and to falling drops.
@MainActor final class Sea {
  static let count = 110
  var h = [Float](repeating: 0, count: count)
  private var v = [Float](repeating: 0, count: count)
  var level: Float = 0.1
  var target: Float = 0.1
  var raining = false
  struct Drop { var u: Float, y: Float, v: Float, r: Float }
  var drops: [Drop] = []
  private(set) var time: Double = 0
  private var last: CFTimeInterval = 0

  var calm: Bool { !raining && drops.isEmpty && abs(target - level) < 0.004 && h.allSatisfy { abs($0) < 1.5 } }

  func push(_ u: Double, _ force: Double) {
    let i = Int((u * Double(Sea.count - 1)).rounded())
    for k in -4...4 where h.indices.contains(i + k) { v[i + k] += Float(force) * (1 - Float(abs(k)) / 5) }
  }

  /// Moves on to now. Several views may ask for the same moment, so this only runs once for it.
  func advance(height: Float) {
    let now = CACurrentMediaTime()
    if last == 0 || now - last > 0.25 { last = now - 1.0 / 60 }
    while now - last >= 1.0 / 60 { last += 1.0 / 60; time += 1.0 / 60; step(height) }
  }

  private func step(_ height: Float) {
    level += (target - level) * 0.03
    let n = Sea.count
    for i in 0..<n { v[i] = (v[i] - 0.018 * h[i]) * 0.975 }
    for _ in 0..<4 { for i in 0..<n { v[i] += (h[max(0, i - 1)] + h[min(n - 1, i + 1)] - 2 * h[i]) * 0.045 } }
    for i in 0..<n { h[i] = min(40, max(-40, h[i] + v[i])) }
    if raining && drops.count < 9 && Float.random(in: 0...1) < 0.22 {
      drops.append(Drop(u: .random(in: 0.03...0.97), y: -12, v: 1, r: .random(in: 4...11)))
    }
    drops = drops.compactMap { d in
      var d = d
      d.v += 0.45; d.y += d.v
      if d.y > surface(Double(d.u), height) { push(Double(d.u), Double(d.r) * 0.55); return nil }
      return d
    }
  }

  func surface(_ u: Double, _ height: Float) -> Float {
    let q = Float(min(1, max(0, u))) * Float(Sea.count - 1), i = min(Sea.count - 2, Int(q))
    let t = Float(time), x = Float(u), calm = min(1, level * 6)
    return height * (1 - level) + h[i] + (h[i + 1] - h[i]) * (q - Float(i)) + (sin(x * 9 + t * 1.1) * 6 + sin(x * 17 - t * 1.6) * 3) * calm
  }
}

/// Draws the pool with one Metal shader.
struct PoolView: NSViewRepresentable {
  let sea: Sea
  let moving: Bool

  func makeCoordinator() -> Renderer { Renderer(sea) }
  func makeNSView(context: Context) -> MTKView {
    let view = MTKView(frame: .zero, device: Renderer.device)
    view.delegate = context.coordinator
    view.layer?.isOpaque = false
    view.clearColor = MTLClearColorMake(0, 0, 0, 0)
    view.colorPixelFormat = .bgra8Unorm
    view.preferredFramesPerSecond = 60
    view.setAccessibilityElement(false)
    return view
  }
  func updateNSView(_ view: MTKView, context: Context) {
    view.isPaused = !moving
    view.enableSetNeedsDisplay = !moving
    if !moving { sea.level = sea.target; view.needsDisplay = true }
  }

  @MainActor final class Renderer: NSObject, MTKViewDelegate {
    static let device = MTLCreateSystemDefaultDevice()
    /// Compiled once, in the background, when the app starts.
    static let pipeline: Task<MTLRenderPipelineState?, Never> = Task.detached(priority: .userInitiated) {
      guard let device = MTLCreateSystemDefaultDevice(), let library = try? await device.makeLibrary(source: shader, options: nil) else { return nil }
      let d = MTLRenderPipelineDescriptor()
      d.vertexFunction = library.makeFunction(name: "corner")
      d.fragmentFunction = library.makeFunction(name: "pool")
      d.colorAttachments[0].pixelFormat = .bgra8Unorm
      return try? await device.makeRenderPipelineState(descriptor: d)
    }
    private let sea: Sea
    private let queue = Renderer.device?.makeCommandQueue()
    private var state: MTLRenderPipelineState?

    init(_ sea: Sea) {
      self.sea = sea
      super.init()
      Task { state = await Renderer.pipeline.value }
    }
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
    func draw(in view: MTKView) {
      let size = view.bounds.size
      // Calm water looks the same at half the rate.
      let rate = sea.calm ? 30 : 60
      if view.preferredFramesPerSecond != rate { view.preferredFramesPerSecond = rate }
      if !view.isPaused { sea.advance(height: Float(size.height)) }
      guard size.width > 1, let state, let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable,
        let buffer = queue?.makeCommandBuffer(), let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
      var uniforms = SIMD8<Float>(Float(size.width), Float(size.height), Float(sea.time.truncatingRemainder(dividingBy: 3600)), sea.level, Float(sea.drops.count), Float(view.drawableSize.width / size.width), 0, 0)
      var heights = sea.h
      var drops = [SIMD4<Float>](repeating: .zero, count: 9)
      for (i, d) in sea.drops.prefix(9).enumerated() { drops[i] = [d.u * Float(size.width), d.y, d.r, 0] }
      encoder.setRenderPipelineState(state)
      encoder.setFragmentBytes(&uniforms, length: 32, index: 0)
      encoder.setFragmentBytes(&heights, length: heights.count * 4, index: 1)
      encoder.setFragmentBytes(&drops, length: 9 * 16, index: 2)
      encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
      encoder.endEncoding()
      buffer.present(drawable)
      buffer.commit()
    }
  }

  static let shader = """
    #include <metal_stdlib>
    using namespace metal;
    struct Corner { float4 at [[position]]; };
    vertex Corner corner(uint i [[vertex_id]]) { float2 p = float2(i & 1, i >> 1) * 2 - 1; return { float4(p, 0, 1) }; }
    static float rnd(float i) { return fract(sin(i * 127.1 + 11.7) * 4375.85453); }
    static float surface(float u, float H, float t, float level, constant float *h) {
      float q = clamp(u, 0.0, 1.0) * 109; int i = min(108, int(q));
      return H * (1 - level) + mix(h[i], h[i + 1], q - i) + (sin(u * 9 + t * 1.1) * 6 + sin(u * 17 - t * 1.6) * 3) * min(1.0, level * 6);
    }
    static void over(thread float4 &c, float3 rgb, float a) { c = float4(rgb * a, a) + c * (1 - a); }
    fragment float4 pool(Corner in [[stage_in]], constant float *u [[buffer(0)]], constant float *h [[buffer(1)]], constant float4 *drops [[buffer(2)]]) {
      float w = u[0], H = u[1], t = u[2], level = u[3];
      float2 p = in.at.xy / u[5];
      float3 gold = float3(1, .773, .18), amber = float3(1, .604, .122), pale = float3(1, .84, .36);
      float top = H * (1 - level), x = p.x / w;
      float y = surface(x, H, t, level, h), back = surface(x, H, t + 1.2, level, h) - 11;
      float4 c = 0;
      over(c, gold, .32 * smoothstep(-.7, .7, p.y - back));
      float in_ = smoothstep(-.7, .7, p.y - y);
      if (in_ > 0) {
        float2 dir = float2(w * .25, max(1.0, H - top));
        float g = clamp(dot(p - float2(0, top), dir) / dot(dir, dir), 0.0, 1.0);
        float3 body = g < .35 ? mix(pale, gold, g / .35) : mix(gold, amber, (g - .35) / .65);
        for (int i = 0; i < 5; i++) {
          float2 at = float2((rnd(i) + sin(t * .12 + i * 2) * .12) * w, top + (.35 + rnd(i + 6) * .7) * (H - top));
          float k = max(0.0, 1 - distance(p, at) / (60 + rnd(i + 2) * 110));
          body = i & 1 ? mix(body, float3(1, .937, .62), k * .8) : mix(body, float3(1, .478, .1), k * .53);
        }
        for (int i = 0; i < 16; i++) {
          float life = fract(rnd(i) + t * (.04 + rnd(i + 3) * .06));
          float2 at = float2(rnd(i + 40) * w + sin(t + i) * 5, H - life * (H - top));
          body = mix(body, float3(1), .55 * (1 - life) * smoothstep(.7, -.7, distance(p, at) - (1.5 + rnd(i + 60) * 4)));
        }
        over(c, body, in_);
      }
      over(c, float3(1, .965, .81), .85 * smoothstep(1.6, .4, abs(p.y - y - 1.5)));
      for (int i = 0; i < int(u[4]); i++) {
        float2 d = p - drops[i].xy; float r = drops[i].z;
        float k = d.y < 0 ? clamp(1 + d.y / (2.2 * r), 0.0, 1.0) : 1;
        float edge = d.y < 0 ? abs(d.x) - r * k * k * (3 - 2 * k) : length(d) - r;
        if (d.y > -2.2 * r) over(c, amber, smoothstep(.7, -.7, edge));
      }
      return c;
    }
    """
}
