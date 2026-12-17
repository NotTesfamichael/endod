import SwiftUI

/// Endod's own pointers: a berry arrow, the same arrow with a bubble for things you can click, and a berry text bar.
enum Pointer {
  case arrow, hand, text

  @MainActor var style: PointerStyle {
    switch self {
    case .arrow: Pointer.arrowStyle
    case .hand: Pointer.handStyle
    case .text: Pointer.textStyle
    }
  }
  @MainActor private static let arrowStyle = PointerStyle.image(Image(nsImage: draw(bubble: false)), hotSpot: UnitPoint(x: 4.0 / 28, y: 3.0 / 28))
  @MainActor private static let handStyle = PointerStyle.image(Image(nsImage: hand()), hotSpot: UnitPoint(x: 10.8 / 28, y: 1.5 / 28))
  @MainActor private static let textStyle = PointerStyle.image(Image(nsImage: beam()), hotSpot: .center)

  private static let berry = NSColor(srgbRed: 1, green: 0.357, blue: 0.208, alpha: 1)
  private static let deep = NSColor(srgbRed: 0.85, green: 0.26, blue: 0.12, alpha: 1)

  // Drawn as shapes, so it is sharp on every screen.
  private static func draw(bubble: Bool) -> NSImage {
    NSImage(size: NSSize(width: 28, height: 28), flipped: true) { _ in
      let p = NSBezierPath()
      p.move(to: NSPoint(x: 4, y: 3)); p.line(to: NSPoint(x: 4.6, y: 19.4)); p.line(to: NSPoint(x: 9.0, y: 15.4)); p.line(to: NSPoint(x: 15.6, y: 14.9)); p.close()
      p.lineJoinStyle = .round
      NSGraphicsContext.saveGraphicsState()
      let shadow = NSShadow(); shadow.shadowColor = .black.withAlphaComponent(0.35); shadow.shadowBlurRadius = 2; shadow.shadowOffset = NSSize(width: 0, height: -1); shadow.set()
      p.lineWidth = 3.4; NSColor.white.setStroke(); p.stroke()
      NSGraphicsContext.restoreGraphicsState()
      p.lineWidth = 1; berry.setStroke(); p.stroke()
      NSGradient(starting: berry, ending: deep)?.draw(in: p, angle: 60)
      if bubble {
        let ring = NSBezierPath(ovalIn: NSRect(x: 14.5, y: 16.5, width: 9, height: 9))
        NSColor.white.withAlphaComponent(0.9).setFill(); ring.fill()
        ring.lineWidth = 2; berry.setStroke(); ring.stroke()
        berry.withAlphaComponent(0.55).setFill(); NSBezierPath(ovalIn: NSRect(x: 16.6, y: 18.4, width: 2.2, height: 2.2)).fill()
      }
      return true
    }
  }
  /// A hand pointing up, for anything you can click: ink outline, paper hand, tomato cuff.
  static func hand() -> NSImage {
    NSImage(size: NSSize(width: 28, height: 28), flipped: true) { _ in
      let ink = NSColor(srgbRed: 0.169, green: 0.122, blue: 0.11, alpha: 1), paper = NSColor(srgbRed: 0.984, green: 0.957, blue: 0.886, alpha: 1)
      func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> NSBezierPath { NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: min(w, h) / 2, yRadius: min(w, h) / 2) }
      let thumb = r(3, 13.6, 7.4, 3.8)
      var turn = AffineTransform(translationByX: 8.5, byY: 16.5); turn.rotate(byDegrees: 35); turn.translate(x: -8.5, y: -16.5); thumb.transform(using: turn)
      let palm = NSBezierPath(roundedRect: NSRect(x: 8, y: 12, width: 15.2, height: 10.5), xRadius: 3.5, yRadius: 3.5)
      let shapes = [r(8.5, 1.5, 4.6, 14), r(12.6, 8, 4.2, 9), r(16.4, 9.5, 4, 8), r(19.8, 11.5, 3.4, 7), palm, thumb]
      let cuff = NSBezierPath(rect: NSRect(x: 9.2, y: 21.6, width: 13.4, height: 4.4))
      for (w, c) in [(5.6, paper.withAlphaComponent(0.85)), (3.0, ink)] as [(CGFloat, NSColor)] {
        c.setStroke(); for s in shapes + [cuff] { s.lineWidth = w; s.lineJoinStyle = .round; s.stroke() }
      }
      paper.setFill(); for s in shapes { s.fill() }
      berry.setFill(); cuff.fill()
      ink.setStroke()
      for (x, y0, y1) in [(12.7, 12.5, 15.5), (16.5, 13.2, 16.2), (19.9, 14.2, 16.6)] as [(CGFloat, CGFloat, CGFloat)] {
        let l = NSBezierPath(); l.move(to: NSPoint(x: x, y: y0)); l.line(to: NSPoint(x: x, y: y1)); l.lineWidth = 1.4; l.lineCapStyle = .round; l.stroke()
      }
      let top = NSBezierPath(); top.move(to: NSPoint(x: 9.2, y: 21.6)); top.line(to: NSPoint(x: 22.6, y: 21.6)); top.lineWidth = 1.6; top.stroke()
      return true
    }
  }
  private static func beam() -> NSImage {
    NSImage(size: NSSize(width: 14, height: 24), flipped: true) { _ in
      let p = NSBezierPath()
      p.move(to: NSPoint(x: 4, y: 3)); p.curve(to: NSPoint(x: 7, y: 5.5), controlPoint1: NSPoint(x: 6, y: 3), controlPoint2: NSPoint(x: 7, y: 4))
      p.curve(to: NSPoint(x: 10, y: 3), controlPoint1: NSPoint(x: 7, y: 4), controlPoint2: NSPoint(x: 8, y: 3))
      p.move(to: NSPoint(x: 7, y: 5.5)); p.line(to: NSPoint(x: 7, y: 18.5))
      p.move(to: NSPoint(x: 4, y: 21)); p.curve(to: NSPoint(x: 7, y: 18.5), controlPoint1: NSPoint(x: 6, y: 21), controlPoint2: NSPoint(x: 7, y: 20))
      p.curve(to: NSPoint(x: 10, y: 21), controlPoint1: NSPoint(x: 7, y: 20), controlPoint2: NSPoint(x: 8, y: 21))
      p.lineCapStyle = .round; p.lineJoinStyle = .round
      p.lineWidth = 4; NSColor.white.setStroke(); p.stroke()
      p.lineWidth = 1.8; berry.setStroke(); p.stroke()
      return true
    }
  }
}

private struct PointerModifier: ViewModifier {
  @AppStorage("macPointer") private var plain = false
  let pointer: Pointer
  func body(content: Content) -> some View {
    content.pointerStyle(plain ? (pointer == .arrow ? .default : pointer == .hand ? .link : .horizontalText) : pointer.style)
  }
}
extension View { func pointer(_ p: Pointer) -> some View { modifier(PointerModifier(pointer: p)) } }

/// A button without decoration, with the click pointer.
struct Plain: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View { configuration.label.opacity(configuration.isPressed ? 0.7 : 1).contentShape(.rect).pointer(.hand) }
}
