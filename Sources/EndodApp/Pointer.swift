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
  @MainActor private static let handStyle = PointerStyle.image(Image(nsImage: draw(bubble: true)), hotSpot: UnitPoint(x: 4.0 / 28, y: 3.0 / 28))
  @MainActor private static let textStyle = PointerStyle.image(Image(nsImage: beam()), hotSpot: .center)

  private static let berry = NSColor(srgbRed: 0.86, green: 0.17, blue: 0.43, alpha: 1)
  private static let deep = NSColor(srgbRed: 0.50, green: 0.06, blue: 0.29, alpha: 1)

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
