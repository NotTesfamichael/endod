import SwiftUI

extension Notification.Name { static let tourStep = Notification.Name("endod.tourStep") }

/// A short tour the first time Endod opens. Each step lights up one part of the window and says what it does.
/// Shown once; Help › Show the Tour brings it back.
struct Welcome: View {
  @AppStorage("welcomed") private var welcomed = false
  @State private var n = 0

  /// What each step points at, in window points, and where the top left of its note sits, so it always fits on screen.
  private struct Step { let title, text: String; let spot: CGRect; let note: CGPoint; var link = false }
  private let steps: [Step] = [
    Step(title: "Welcome to Endod", text: "Endod shows what fills your disk and lets you choose what goes. It only reads until you say so.",
         spot: .zero, note: CGPoint(x: 430, y: 150)),
    Step(title: "Open a page", text: "Pick one of these to see what takes space. Every bubble is one thing, as big as the space it takes. Click one to choose it; tomato means it goes.",
         spot: CGRect(x: 8, y: 186, width: 202, height: 152), note: CGPoint(x: 250, y: 170)),
    Step(title: "Drag to arrange", text: "On those pages, drag a bubble anywhere, or drop it on another to swap them. Endod keeps your layout. View › Put Bubbles and Blocks Back undoes it.",
         spot: .zero, note: CGPoint(x: 430, y: 220)),
    Step(title: "Bubbles or blocks", text: "Prefer tiles? Switch between Bubbles and Blocks here, or in View › Look.",
         spot: CGRect(x: 918, y: 722, width: 96, height: 32), note: CGPoint(x: 640, y: 430)),
    Step(title: "Dry run is on", text: "Nothing gets removed while Dry run is on. Turn it off when you want to clean for real.",
         spot: CGRect(x: 1016, y: 722, width: 96, height: 32), note: CGPoint(x: 720, y: 430)),
    Step(title: "Made by \(Owner.handle)", text: "Found a problem or have an idea? Click the name in the sidebar to find me on GitHub.",
         spot: CGRect(x: 8, y: 726, width: 176, height: 26), note: CGPoint(x: 230, y: 270), link: true),
  ]

  var body: some View {
    let s = steps[n]
    ZStack(alignment: .topLeading) {
      // Dims the window except the part this step is about.
      Canvas { c, size in
        var p = Path(CGRect(origin: .zero, size: size))
        if s.spot != .zero { p.addRoundedRect(in: s.spot.insetBy(dx: -6, dy: -6), cornerSize: CGSize(width: 10, height: 10)) }
        c.fill(p, with: .color(Ink.ink.color.opacity(0.8)), style: FillStyle(eoFill: true))
        if s.spot != .zero { c.stroke(Path(roundedRect: s.spot.insetBy(dx: -6, dy: -6), cornerRadius: 10), with: .color(Ink.go.color), lineWidth: 3) }
      }
      .frame(width: Root.window.width, height: Root.window.height).contentShape(.rect).onTapGesture {}
      note(s).offset(x: s.note.x, y: s.note.y)
    }
    .frame(width: Root.window.width, height: Root.window.height)
    .transition(.opacity)
    .onReceive(NotificationCenter.default.publisher(for: .tourStep)) { if let k = $0.object as? Int { n = k } }
  }

  private func note(_ s: Step) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      if n == 0 || n == steps.count - 1 { CatLogo().frame(width: 120, height: 92).frame(maxWidth: .infinity) }
      Text.label("\(n + 1) of \(steps.count)", 10).foregroundStyle(Ink.soft.color)
      Text(s.title.uppercased()).font(.disp(34)).foregroundStyle(Ink.ink.color).fixedSize(horizontal: false, vertical: true)
      Text(s.text).font(.system(size: 14)).foregroundStyle(Ink.soft.color).fixedSize(horizontal: false, vertical: true)
      if s.link { Link("Open \(Owner.handle) on GitHub", destination: Owner.profile).font(.system(size: 13, weight: .bold)).foregroundStyle(Ink.ink.color).underline().pointer(.hand) }
      HStack(spacing: 10) {
        if n < steps.count - 1 { Button("Skip") { finish() }.buttonStyle(Chunky(alt: true, small: true)) }
        Spacer(minLength: 0)
        if n > 0 { Button("Back") { withAnimation(.smoothly) { n -= 1 } }.buttonStyle(Chunky(alt: true, small: true)) }
        Button(n < steps.count - 1 ? "Next" : "Start") { if n < steps.count - 1 { withAnimation(.smoothly) { n += 1 } } else { finish() } }
          .buttonStyle(Chunky(small: true)).keyboardShortcut(.defaultAction)
      }
      .padding(.top, 4)
    }
    .padding(22).frame(width: 340, alignment: .leading)
    .background(Ink.paper3.color).overlay { Rectangle().strokeBorder(Ink.ink.color, lineWidth: 3) }
    .background { Ink.ink.color.offset(x: 5, y: 5) }
  }

  static func go(_ k: Int) { NotificationCenter.default.post(name: .tourStep, object: k) }
  private func finish() { withAnimation(.smoothly) { welcomed = true } }
}
