import AVFoundation
import AppKit
import os

/// Short square-wave blips, made on the spot. No sound files, and silent when Sound is off,
/// Reduce Motion is on, or Endod is in the background.
enum Sound {
  struct Tone { var at: Double; let len, from, to, vol: Double; let square: Bool }
  private static let lock = OSAllocatedUnfairLock(initialState: (tones: [Tone](), phase: [Double](), now: 0.0))
  nonisolated(unsafe) private static var engine: AVAudioEngine?
  nonisolated(unsafe) static var on = UserDefaults.standard.object(forKey: "sound") as? Bool ?? true

  @MainActor static func blip(_ f: Double, _ len: Double = 0.07, _ to: Double? = nil, _ vol: Double = 0.03, square: Bool = true, after: Double = 0) {
    guard on, NSApp.isActive, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
    start()
    lock.withLock { s in
      if s.tones.count > 24 { return }
      s.tones.append(Tone(at: s.now + after, len: len, from: f, to: to ?? f, vol: vol, square: square)); s.phase.append(0)
    }
  }
  @MainActor static func tune() { for (k, f) in [523.0, 659, 784, 1046].enumerated() { blip(f, k == 3 ? 0.22 : 0.09, f, 0.035, after: Double(k) * 0.09) } }

  private static func start() {
    guard engine == nil else { return }
    let e = AVAudioEngine(), rate = e.outputNode.outputFormat(forBus: 0).sampleRate
    let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)!
    let node = AVAudioSourceNode(format: format) { _, _, frames, list in
      let buffers = UnsafeMutableAudioBufferListPointer(list)
      let out = buffers[0].mData!.assumingMemoryBound(to: Float.self)
      lock.withLock { s in
        for n in 0..<Int(frames) {
          var v = 0.0
          let t = s.now
          for k in s.tones.indices {
            let tone = s.tones[k], u = (t - tone.at) / tone.len
            guard u >= 0, u < 1 else { continue }
            let f = tone.from * pow(tone.to / tone.from, u)
            s.phase[k] = (s.phase[k] + f / rate).truncatingRemainder(dividingBy: 1)
            let p = s.phase[k], wave = tone.square ? (p < 0.5 ? 1.0 : -1.0) : 4 * abs(p - 0.5) - 1
            v += wave * tone.vol * pow(0.0001 / tone.vol, u) * 2
          }
          out[n] = Float(max(-1, min(1, v)))
          s.now += 1 / rate
        }
        var k = 0
        while k < s.tones.count { if s.now > s.tones[k].at + s.tones[k].len { s.tones.remove(at: k); s.phase.remove(at: k) } else { k += 1 } }
      }
      for b in buffers.dropFirst() { memcpy(b.mData, out, Int(b.mDataByteSize)) }
      return noErr
    }
    e.attach(node); e.connect(node, to: e.mainMixerNode, format: format)
    try? e.start()
    engine = e
  }
}
