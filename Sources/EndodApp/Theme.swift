import EndodCore
import SwiftUI

/// A color kept as numbers, so the woven drawings can mix it.
struct RGB: Hashable {
  var r, g, b: Double
  init(_ hex: UInt32) { r = Double(hex >> 16 & 255) / 255; g = Double(hex >> 8 & 255) / 255; b = Double(hex & 255) / 255 }
  init(r: Double, g: Double, b: Double) { self.r = r; self.g = g; self.b = b }
  var color: Color { Color(.sRGB, red: r, green: g, blue: b) }
  var cg: CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: 1) }
  func mix(_ o: RGB, _ k: Double) -> RGB {
    if k < 0.01 { return self }
    if k > 0.99 { return o }
    return RGB(r: r + (o.r - r) * k, g: g + (o.g - g) * k, b: b + (o.b - b) * k)
  }
  /// True for colors that need dark thread on top.
  var light: Bool { r * 0.3 + g * 0.59 + b * 0.11 > 165.0 / 255 }
}

/// Paper, dark ink and one tomato. Tomato only ever means "this goes".
/// Everything that stays is woven in cobalt, forest, teal, marigold or purple.
enum Ink {
  static let paper = RGB(0xf7ecd3), paper2 = RGB(0xebddb9), paper3 = RGB(0xfbf4e2), desk = RGB(0xe0cfa2)
  static let ink = RGB(0x2b1f1c), soft = RGB(0x6a564c), go = RGB(0xff5b35), go2 = RGB(0xd9431f)
  static let gold = RGB(0xe3b25a), forest = RGB(0x3e6b3c), cobalt = RGB(0x3b4ba3), teal = RGB(0x4f9a92)
  static let marigold = RGB(0xe9b231), purple = RGB(0x7b5ea7), berry = RGB(0xf2b134), cream = RGB(0xefe0bd), grass = RGB(0x8fb36a)
}

/// Three grounds: paper for the pages that free space, dark cloth with gold for the pages that control the Mac, sand for the rest.
struct Dress: Equatable {
  let bg, ink, dim, go, panel, pin, edge: RGB
  let stay: [RGB]
  var dark: Bool { self == .dark }
  static let paper = Dress(bg: Ink.paper, ink: Ink.ink, dim: Ink.soft, go: Ink.go, panel: Ink.paper3, pin: Ink.ink, edge: Ink.ink, stay: [Ink.cobalt, Ink.forest, Ink.teal, Ink.marigold])
  static let dark = Dress(bg: Ink.ink, ink: Ink.paper, dim: RGB(0xcdb99a), go: Ink.go, panel: RGB(0x1f1613), pin: RGB(0xf3e6c8), edge: RGB(0x120b09), stay: [Ink.gold, RGB(0xf3e6c8), Ink.marigold, Ink.grass])
  static let sand = Dress(bg: Ink.paper2, ink: Ink.ink, dim: Ink.soft, go: Ink.go, panel: Ink.paper3, pin: Ink.ink, edge: Ink.ink, stay: [Ink.purple, Ink.cobalt, Ink.teal, Ink.marigold])
}

extension Font {
  /// Titles: SF Pro, heaviest weight, narrow, in capitals.
  static func disp(_ size: CGFloat) -> Font { .system(size: size, weight: .black).width(.compressed) }
  /// Labels and commands.
  static func mono(_ size: CGFloat = 11, _ weight: Font.Weight = .medium) -> Font { .system(size: size, weight: weight, design: .monospaced) }
}

extension Text {
  /// A small capital label in SF Mono.
  static func label(_ s: String, _ size: CGFloat = 11) -> Text { Text(s.uppercased()).font(.mono(size)).tracking(size * 0.12) }
}

// Written out by hand rather than with @Entry, so the app builds with the Command Line Tools alone.
private struct DressKey: EnvironmentKey { static let defaultValue = Dress.paper }
private struct MovingKey: EnvironmentKey { static let defaultValue = true }
extension EnvironmentValues {
  var dress: Dress { get { self[DressKey.self] } set { self[DressKey.self] = newValue } }
  /// False while the window is hidden or Reduce Motion is on.
  var moving: Bool { get { self[MovingKey.self] } set { self[MovingKey.self] = newValue } }
}

extension Animation {
  static let bouncy = Animation.spring(response: 0.42, dampingFraction: 0.72)
  static let smoothly = Animation.spring(response: 0.45, dampingFraction: 0.88)
}

enum Page: String, CaseIterable, Identifiable {
  case overview, caches, projects, files, map, apps, ai, startup, guardian, tweaks, autopilot, history
  var id: String { rawValue }
  var name: String {
    switch self {
    case .overview: "Overview"; case .caches: "Caches"; case .projects: "Projects"; case .files: "Files"
    case .map: "Disk map"; case .apps: "Apps"; case .ai: "Apple Intelligence"; case .startup: "Startup"
    case .guardian: "Security"; case .tweaks: "Tweaks"; case .autopilot: "Autopilot"; case .history: "History"
    }
  }
  /// The name in the sidebar and on the stage.
  var short: String { self == .ai ? "AI" : name }
  var command: String {
    switch self {
    case .overview: "scan"; case .caches: "gc"; case .projects: "modules"; case .files: "big"; case .map: "map"; case .apps: "apps"
    case .ai: "ai"; case .startup: "daemons"; case .guardian: "guard"; case .tweaks: "flags"; case .autopilot: "cron"; case .history: "log"
    }
  }
  var symbol: String {
    switch self {
    case .overview: "house"; case .caches: "trash"; case .projects: "folder"; case .files: "doc"; case .map: "square.grid.3x2"; case .apps: "square.grid.2x2"
    case .ai: "sparkle"; case .startup: "power"; case .guardian: "shield"; case .tweaks: "slider.horizontal.3"; case .autopilot: "clock"; case .history: "arrow.uturn.backward"
    }
  }
  var dress: Dress {
    switch self {
    case .startup, .guardian, .tweaks, .autopilot: .dark
    case .map, .apps, .ai, .history: .sand
    default: .paper
    }
  }
  /// One line on the page card.
  var quip: String {
    switch self {
    case .overview: "Seven cloths. The tomato parts can go."
    case .caches: "Your tools will happily build these again."
    case .projects: "node_modules weighs more than your code. Again."
    case .files: "Big files love to hide in Downloads."
    case .map: "Bigger patch, more space. Click one to go inside."
    case .apps: "An app leaves with all its stuff. No crumbs."
    case .ai: "Models are big. Some are very big."
    case .startup: "Fewer things starting means a faster login."
    case .guardian: "Endod only looks until you press fix."
    case .tweaks: "Hidden settings. Every one can be undone."
    case .autopilot: "Small jobs that run while you do other things."
    case .history: "Changed your mind? Most things can go back."
    }
  }
  /// How the page card arrives.
  var crash: String {
    switch self {
    case .overview, .guardian: "slam"; case .caches: "drop"; case .projects: "swing"; case .files, .autopilot: "slide"; case .map, .tweaks: "spin"
    case .apps, .history: "launch"; case .ai: "tilt"; case .startup: "swingR"
    }
  }
  /// The hem woven on top of the page card: motif and color.
  var hem: (Int, RGB) {
    let all: [(Int, RGB)] = [(0, Ink.marigold), (2, Ink.cobalt), (1, Ink.forest), (0, Ink.teal), (3, Ink.purple), (4, Ink.marigold), (2, Ink.purple), (1, Ink.gold), (0, Ink.gold), (3, Ink.grass), (4, Ink.gold), (2, Ink.teal)]
    return all[Page.allCases.firstIndex(of: self)!]
  }
  /// The kind of items this page cleans, when it cleans any.
  var section: EndodCore.Section? {
    switch self { case .overview, .caches: .caches; case .projects: .projects; case .files: .files; case .map: .map; case .apps: .apps; case .startup: .leftovers; default: nil }
  }
  static let groups: [(String?, [Page])] = [
    (nil, [.overview]), ("Free up space", [.caches, .projects, .files, .map, .apps]),
    ("Control this Mac", [.ai, .startup, .guardian, .tweaks]), ("In the background", [.autopilot, .history]),
  ]
}

// MARK: - Controls

/// The chunky button: thick outline, a hard shadow, and a bevel at the bottom.
struct Chunky: ButtonStyle {
  @Environment(\.isEnabled) private var enabled
  var alt = false
  var small = false
  var size: CGFloat?
  func makeBody(configuration: Configuration) -> some View {
    let down = configuration.isPressed && enabled
    let face = !enabled ? Ink.paper2 : alt ? Ink.paper3 : Ink.go, bevel = !enabled ? Ink.desk : alt ? Ink.paper2 : Ink.go2
    configuration.label.font(.disp(size ?? (small ? 21 : 27))).lineLimit(1).minimumScaleFactor(0.6)
      .foregroundStyle(enabled ? Ink.ink.color : Ink.soft.color)
      .padding(.horizontal, alt ? 18 : 12).frame(maxWidth: alt ? nil : .infinity).frame(height: small ? 46 : 56)
      .background(alignment: .bottom) { ZStack(alignment: .bottom) { face.color; bevel.color.frame(height: down ? 3 : 6) } }
      .overlay { Rectangle().strokeBorder(Ink.ink.color, lineWidth: 3) }
      .background { Ink.ink.color.offset(x: down ? 1 : 3, y: down ? 1 : 3) }
      .offset(x: down ? 2 : 0, y: down ? 2 : 0)
      .contentShape(.rect).pointer(enabled ? .hand : .arrow)
  }
}

/// A small outlined button inside a row.
struct Put: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    let down = configuration.isPressed
    configuration.label.font(.system(size: 12.5, weight: .bold)).foregroundStyle(Ink.ink.color).padding(.horizontal, 11).frame(height: 30)
      .background(Ink.paper3.color).overlay { Rectangle().strokeBorder(Ink.ink.color, lineWidth: 3) }
      .background { if !down { Ink.ink.color.offset(x: 2, y: 2) } }
      .offset(x: down ? 2 : 0, y: down ? 2 : 0).contentShape(.rect).pointer(.hand)
  }
}

/// A square check box. Tomato when the thing goes.
struct Box: View {
  let on: Bool
  var mixed = false
  var off = false
  var side: CGFloat = 20
  var body: some View {
    ZStack(alignment: .bottom) {
      (on || mixed ? Ink.go : Ink.paper2).color
      if on || mixed { Ink.go2.color.frame(height: 4) }
      if mixed { Ink.ink.color.frame(width: side * 0.45, height: 3).frame(maxHeight: .infinity) }
    }
    .frame(width: side, height: side).overlay { Rectangle().strokeBorder(Ink.ink.color, lineWidth: 3) }
    .opacity(off ? 0.35 : 1).animation(.easeOut(duration: 0.12), value: on)
  }
}

/// A rounded switch with a knob that glides across. Ink when on, paper when off; no other colour.
/// Like a real switch, the knob stretches while it's held and settles without a bounce.
struct Sw: ToggleStyle {
  func makeBody(configuration: Configuration) -> some View {
    Button { configuration.isOn.toggle() } label: { EmptyView() }
      .buttonStyle(Track(on: configuration.isOn))
      .accessibilityAddTraits(.isToggle).accessibilityValue(configuration.isOn ? "On" : "Off")
  }

  private struct Track: ButtonStyle {
    let on: Bool
    func makeBody(configuration: Configuration) -> some View {
      let held = configuration.isPressed
      ZStack(alignment: on ? .trailing : .leading) {
        Capsule().fill(Ink.paper2.color)
        Capsule().fill(Ink.ink.color).opacity(on ? 1 : 0)
        Capsule().strokeBorder(Ink.ink.color, lineWidth: 2)
        Capsule().fill(Ink.paper3.color)
          .overlay { Capsule().strokeBorder(Ink.ink.color, lineWidth: 2).opacity(on ? 0 : 1) }
          .shadow(color: Ink.ink.color.opacity(0.28), radius: 1.5, y: 1)
          .frame(width: held ? 27 : 21, height: 21).padding(3)
      }
      .frame(width: 48, height: 27).contentShape(Capsule())
      .animation(.smooth(duration: 0.32), value: on)
      .animation(.smooth(duration: 0.2), value: held)
    }
  }
}

/// A row of tabs with thick dividers.
struct Tabs: View {
  let options: [(id: String, name: String)]
  let current: String
  var sort: (String, () -> Void)?
  let pick: (String) -> Void
  var body: some View {
    HStack(spacing: 0) {
      ForEach(Array(options.enumerated()), id: \.element.id) { n, o in
        if n > 0 { Ink.ink.color.frame(width: 3) }
        Button { Sound.blip(620, 0.03); pick(o.id) } label: {
          Text.label(o.name, 10).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 4).frame(maxWidth: .infinity).frame(height: 32)
            .foregroundStyle(o.id == current ? Ink.paper.color : Ink.ink.color).background(o.id == current ? Ink.ink.color : .clear).contentShape(.rect)
        }.buttonStyle(Plain()).accessibilityAddTraits(o.id == current ? .isSelected : [])
      }
      if let sort {
        Ink.ink.color.frame(width: 3)
        Button(action: sort.1) { Text.label(sort.0, 10).lineLimit(1).padding(.horizontal, 9).frame(height: 32).background(Ink.paper2.color).contentShape(.rect) }.buttonStyle(Plain())
      }
    }
    .frame(height: 38).foregroundStyle(Ink.ink.color).overlay { Rectangle().strokeBorder(Ink.ink.color, lineWidth: 3) }
  }
}

/// A strip of woven band, for the tops of cards and dialogs.
struct Hem: View {
  let kind: Int
  let color: RGB
  var height: CGFloat = 22
  var body: some View {
    Canvas { c, s in
      c.withCGContext { g in Weave.band(g, y: 0, h: Double(s.height), k: kind, col: color, goes: false, w: Double(s.width)) }
    }
    .frame(height: height).overlay(alignment: .bottom) { Ink.ink.color.frame(height: 3) }.accessibilityHidden(true)
  }
}

/// A dashed line between rows.
struct Dashes: View {
  var color = Ink.desk
  var body: some View {
    Line().stroke(color.color, style: StrokeStyle(lineWidth: 2, dash: [5, 3])).frame(height: 2)
  }
  struct Line: Shape { func path(in r: CGRect) -> Path { Path { $0.move(to: CGPoint(x: 0, y: r.midY)); $0.addLine(to: CGPoint(x: r.maxX, y: r.midY)) } } }
}
