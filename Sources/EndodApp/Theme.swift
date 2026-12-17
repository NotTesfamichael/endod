import EndodCore
import SwiftUI

/// A color from lightness, strength and hue, so every section keeps the same contrast.
func oklch(_ l: Double, _ c: Double, _ h: Double, _ alpha: Double = 1) -> Color {
  let a = c * cos(h * .pi / 180), b = c * sin(h * .pi / 180)
  let x = pow(l + 0.3963377774 * a + 0.2158037573 * b, 3)
  let y = pow(l - 0.1055613458 * a - 0.0638541728 * b, 3)
  let z = pow(l - 0.0894841775 * a - 1.2914855480 * b, 3)
  func gamma(_ v: Double) -> Double {
    let v = min(1, max(0, v))
    return v <= 0.0031308 ? 12.92 * v : 1.055 * pow(v, 1 / 2.4) - 0.055
  }
  return Color(.sRGB,
    red: gamma(4.0767416621 * x - 3.3077115913 * y + 0.2309699292 * z),
    green: gamma(-1.2684380046 * x + 2.6097574011 * y - 0.3413193965 * z),
    blue: gamma(-0.0041960863 * x - 0.7034186147 * y + 1.7076147010 * z), opacity: alpha)
}

struct Theme: Equatable {
  var hue: Double = 265
  var dark = false
  static let gold = Color(.sRGB, red: 1, green: 0.773, blue: 0.18)
  static let amber = Color(.sRGB, red: 1, green: 0.604, blue: 0.122)
  static var fill: LinearGradient { LinearGradient(colors: [gold, amber], startPoint: .top, endPoint: .bottom) }

  private func pick(_ l: Color, _ d: Color) -> Color { dark ? d : l }
  var window: Color { pick(oklch(0.952, 0.01, hue), oklch(0.19, 0.022, hue)) }
  var card: Color { pick(.white, oklch(0.245, 0.026, hue)) }
  var well: Color { pick(oklch(0.955, 0.012, hue), oklch(0.3, 0.03, hue)) }
  var up: Color { pick(oklch(0.925, 0.02, hue), oklch(0.355, 0.035, hue)) }
  var ink: Color { pick(oklch(0.21, 0.03, hue), oklch(0.97, 0.006, hue)) }
  var paper: Color { pick(.white, oklch(0.2, 0.03, hue)) }
  var dim: Color { pick(oklch(0.47, 0.03, hue), oklch(0.78, 0.02, hue)) }
  var line: Color { pick(oklch(0.25, 0.03, hue, 0.09), oklch(0.95, 0.02, hue, 0.1)) }
  var accent: Color { pick(oklch(0.52, 0.19, hue), oklch(0.76, 0.14, hue)) }
  var warn: Color { pick(Color(.sRGB, red: 0.7, green: 0.15, blue: 0.12), Color(.sRGB, red: 1, green: 0.67, blue: 0.61)) }
  var shadow: Color { dark ? .black.opacity(0.35) : oklch(0.3, 0.08, hue, 0.14) }
}

extension EnvironmentValues {
  @Entry var theme = Theme()
  /// False while the window is hidden or Reduce Motion is on.
  @Entry var moving = true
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
  var command: String {
    switch self {
    case .overview: "scan"; case .caches: "gc"; case .projects: "modules"; case .files: "big"; case .map: "map"; case .apps: "apps"
    case .ai: "ai"; case .startup: "daemons"; case .guardian: "guard"; case .tweaks: "flags"; case .autopilot: "cron"; case .history: "log"
    }
  }
  var symbol: String {
    switch self {
    case .overview: "cube"; case .caches: "trash"; case .projects: "folder"; case .files: "doc"; case .map: "circle.hexagongrid"; case .apps: "square.grid.2x2"
    case .ai: "sparkle"; case .startup: "power"; case .guardian: "shield"; case .tweaks: "slider.horizontal.3"; case .autopilot: "clock"; case .history: "arrow.uturn.backward"
    }
  }
  var hue: Double {
    switch self {
    case .overview: 265; case .caches: 25; case .projects: 152; case .files: 205; case .map: 300; case .apps: 250
    case .ai: 345; case .startup: 52; case .guardian: 180; case .tweaks: 282; case .autopilot: 232; case .history: 110
    }
  }
  /// The kind of items this page cleans, when it cleans any.
  var section: EndodCore.Section? {
    switch self { case .overview, .caches: .caches; case .projects: .projects; case .files: .files; case .map: .map; case .apps: .apps; case .startup: .leftovers; default: nil }
  }
  static let groups: [(String?, [Page])] = [
    (nil, [.overview]), ("Free up space", [.caches, .projects, .files, .map, .apps]),
    ("Control this Mac", [.ai, .startup, .guardian, .tweaks]), ("Background", [.autopilot, .history]),
  ]
}

// MARK: - Shared pieces

struct Card: ViewModifier {
  @Environment(\.theme) private var theme
  var radius: CGFloat = 20
  func body(content: Content) -> some View {
    content.background { RoundedRectangle(cornerRadius: radius, style: .continuous).fill(theme.card).shadow(color: theme.shadow, radius: 12, y: 6) }
  }
}
extension View { func card(_ radius: CGFloat = 20) -> some View { modifier(Card(radius: radius)) } }

struct Pill: ButtonStyle {
  @Environment(\.theme) private var theme
  @Environment(\.isEnabled) private var enabled
  var main = false
  var big = false
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(.system(size: big ? 15 : 13, weight: .semibold)).lineLimit(1)
      .padding(.horizontal, big ? 24 : 14).frame(height: big ? 48 : 32)
      .foregroundStyle(main ? theme.paper : theme.ink)
      .background {
        // Big buttons can sit on gold or on a card of their own color, so they carry an outline.
        if big && !main { Capsule().fill(theme.card).shadow(color: .black.opacity(0.18), radius: 8, y: 4).overlay { Capsule().strokeBorder(theme.ink.opacity(0.16)) } }
        else { Capsule().fill(main ? theme.ink : theme.up) }
      }
      .opacity(enabled ? 1 : 0.45)
      .scaleEffect(configuration.isPressed ? 0.95 : 1)
      .animation(.bouncy, value: configuration.isPressed)
      .contentShape(.capsule).pointer(enabled ? .hand : .arrow)
  }
}

struct Round: ButtonStyle {
  @Environment(\.theme) private var theme
  @State private var over = false
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.font(.system(size: 13, weight: .medium)).frame(width: 32, height: 32)
      .background(over ? theme.up : .clear, in: .rect(cornerRadius: 10, style: .continuous))
      .scaleEffect(configuration.isPressed ? 0.88 : 1).animation(.bouncy, value: configuration.isPressed)
      .contentShape(.rect).pointer(.hand).onHover { over = $0 }
  }
}

struct Check: View {
  @Environment(\.theme) private var theme
  let on: Bool
  var mixed = false
  var off = false
  var body: some View {
    RoundedRectangle(cornerRadius: 5.5, style: .continuous)
      .fill(on || mixed ? theme.accent : theme.well)
      .overlay { RoundedRectangle(cornerRadius: 5.5, style: .continuous).strokeBorder(on || mixed ? .clear : theme.dim.opacity(0.45)) }
      .overlay {
        Image(systemName: mixed ? "minus" : "checkmark").font(.system(size: 9.5, weight: .heavy)).foregroundStyle(theme.dark ? .black : .white)
          .scaleEffect(on || mixed ? 1 : 0.2).opacity(on || mixed ? 1 : 0)
      }
      .frame(width: 17, height: 17).opacity(off ? 0.35 : 1).animation(.bouncy, value: on)
  }
}

struct Switch: ToggleStyle {
  @Environment(\.theme) private var theme
  func makeBody(configuration: Configuration) -> some View {
    Button { configuration.isOn.toggle() } label: {
      Capsule().fill(configuration.isOn ? theme.accent : theme.dim.opacity(0.35)).frame(width: 42, height: 25)
        .overlay(alignment: configuration.isOn ? .trailing : .leading) {
          Circle().fill(.white).shadow(color: .black.opacity(0.25), radius: 2, y: 1).padding(3)
        }
        .animation(.bouncy, value: configuration.isOn)
    }
    .buttonStyle(Plain()).accessibilityAddTraits(.isToggle).accessibilityValue(configuration.isOn ? "On" : "Off")
  }
}

/// The endod berry from above, with a soap bubble rising.
struct Berry: View {
  @Environment(\.moving) private var moving
  @State private var up = false
  var body: some View {
    GeometryReader { g in
      let s = g.size.width / 32
      ZStack {
        ForEach(0..<6) { i in
          let a = Double(i) * 1.2566
          Circle().frame(width: 14 * s, height: 14 * s)
            .position(x: (i == 5 ? 16 : 16 + 7.2 * sin(a)) * s, y: (i == 5 ? 17 : 17 - 7.2 * cos(a)) * s)
        }
        .foregroundStyle(LinearGradient(colors: [Color(.sRGB, red: 0.94, green: 0.27, blue: 0.49), Color(.sRGB, red: 0.55, green: 0.08, blue: 0.32)], startPoint: .topLeading, endPoint: .bottomTrailing))
        Path { p in
          for i in 0..<5 {
            let a = Double(i) * 1.2566
            p.move(to: CGPoint(x: 16 * s, y: 17 * s)); p.addLine(to: CGPoint(x: (16 + 3.8 * sin(a)) * s, y: (17 - 3.8 * cos(a)) * s))
          }
        }.stroke(Color(.sRGB, red: 0.36, green: 0.04, blue: 0.21), style: StrokeStyle(lineWidth: 1.5 * s, lineCap: .round))
        Circle().stroke(Color(.sRGB, red: 0.94, green: 0.27, blue: 0.49), lineWidth: 1.3 * s).frame(width: 6 * s, height: 6 * s)
          .position(x: 26 * s, y: 6 * s).offset(y: up ? -8 * s : 0).scaleEffect(up ? 1.2 : 1, anchor: .topTrailing).opacity(up ? 0 : 1)
      }
    }
    .task(id: moving) {
      while moving && !Task.isCancelled {
        try? await Task.sleep(for: .seconds(4))
        withAnimation(.easeOut(duration: 1.1)) { up = true }
        try? await Task.sleep(for: .seconds(1.2))
        up = false
      }
    }
    .accessibilityHidden(true)
  }
}
