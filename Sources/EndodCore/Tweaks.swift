import Foundation

public enum Value: Codable, Equatable, Sendable {
  case bool(Bool), int(Int), double(Double), text(String)

  var object: Any {
    switch self { case .bool(let v): v; case .int(let v): v; case .double(let v): v; case .text(let v): v }
  }
  public var words: String {
    switch self { case .bool(let v): v ? "true" : "false"; case .int(let v): "\(v)"; case .double(let v): "\(v)"; case .text(let v): v }
  }
  func matches(_ other: Any?) -> Bool {
    guard let other else { return false }
    if case .text(let v) = self { return other as? String == v }
    guard let a = object as? NSNumber, let b = other as? NSNumber ?? (other as? String).flatMap(Double.init).map(NSNumber.init) else { return false }
    return abs(a.doubleValue - b.doubleValue) < 0.0001
  }
}

public struct Change: Sendable {
  public let domain: String
  public let key: String
  public let value: Value
  /// Set through the profile instead of the user's own settings.
  public let profile: Bool
  public var words: String { "\(domain == "NSGlobalDomain" ? "Global" : domain) \(key) = \(value.words)" }
}

public struct Tweak: Identifiable, Sendable {
  public let id: String
  public let group: String
  public let name: String
  public let detail: String
  public let changes: [Change]
  public var restart: String?
  public var note = ""
  public var usesProfile: Bool { changes.contains { $0.profile } }
}

/// macOS settings that are hard to find or have no switch.
public enum Tweaks {
  public static let groups = ["Developer", "Finder", "Dock and windows", "Screenshots", "Typing", "Privacy"]

  private static let finder = "com.apple.finder", dock = "com.apple.dock", global = "NSGlobalDomain"

  private static func t(_ id: String, _ group: String, _ name: String, _ detail: String, _ changes: [(String, String, Value)], restart: String? = nil, note: String = "") -> Tweak {
    Tweak(id: id, group: group, name: name, detail: detail, changes: changes.map { Change(domain: $0.0, key: $0.1, value: $0.2, profile: false) }, restart: restart, note: note)
  }
  private static func p(_ id: String, _ name: String, _ detail: String, _ domain: String, _ key: String, _ value: Value, note: String = "") -> Tweak {
    Tweak(id: id, group: "Privacy", name: name, detail: detail, changes: [Change(domain: domain, key: key, value: value, profile: true)], restart: nil, note: note)
  }

  public static let all: [Tweak] = [
    t("build-times", "Developer", "Show build times in Xcode", "Xcode writes how long each build took next to its result.", [("com.apple.dt.Xcode", "ShowBuildOperationDuration", .bool(true))], note: "Quit and open Xcode to see it."),
    t("web-inspector", "Developer", "Inspect web views in apps", "Adds Inspect Element to apps that show web pages and allow it.", [(global, "WebKitDeveloperExtras", .bool(true))], note: "Each app needs to be reopened."),
    t("plain-textedit", "Developer", "Plain text in TextEdit", "New TextEdit documents start as plain text.", [("com.apple.TextEdit", "RichText", .int(0))]),
    t("no-network-dsstore", "Developer", "No .DS_Store on network drives", "Finder stops leaving hidden files on servers you share with others.", [("com.apple.desktopservices", "DSDontWriteNetworkStores", .bool(true))], note: "Takes effect after you log out and in."),
    t("no-usb-dsstore", "Developer", "No .DS_Store on USB drives", "Finder stops leaving hidden files on USB drives.", [("com.apple.desktopservices", "DSDontWriteUSBStores", .bool(true))], note: "Takes effect after you log out and in."),
    t("function-keys", "Developer", "Use F1 to F12 as function keys", "Press fn for brightness and volume instead.", [(global, "com.apple.keyboard.fnState", .bool(true))], note: "Takes effect after you log out and in."),

    t("extensions", "Finder", "Always show file extensions", "Every file name ends with its type, such as .json or .png.", [(global, "AppleShowAllExtensions", .bool(true))], restart: "Finder"),
    t("hidden", "Finder", "Show hidden files", "Files starting with a dot, such as .env, appear dimmed.", [(finder, "AppleShowAllFiles", .bool(true))], restart: "Finder"),
    t("path-bar", "Finder", "Path bar", "The full location of the open folder runs along the bottom.", [(finder, "ShowPathbar", .bool(true))], restart: "Finder"),
    t("status-bar", "Finder", "Status bar", "The number of items and the free space, at the bottom.", [(finder, "ShowStatusBar", .bool(true))], restart: "Finder"),
    t("title-path", "Finder", "Full path in the title", "The window title shows where the folder is, not just its name.", [(finder, "_FXShowPosixPathInTitle", .bool(true))], restart: "Finder"),
    t("folders-first", "Finder", "Folders before files", "When sorted by name, folders come first.", [(finder, "_FXSortFoldersFirst", .bool(true))], restart: "Finder"),
    t("search-here", "Finder", "Search the open folder", "A Finder search starts in the folder you're looking at, not the whole Mac.", [(finder, "FXDefaultSearchScope", .text("SCcf"))], restart: "Finder"),
    t("rename-freely", "Finder", "Rename extensions without a warning", "Finder no longer asks when you change .txt to .md.", [(finder, "FXEnableExtensionChangeWarning", .bool(false))], restart: "Finder"),
    t("old-trash", "Finder", "Empty old Trash", "Finder deletes items that have been in the Trash for 30 days.", [(finder, "FXRemoveOldTrashItems", .bool(true))], restart: "Finder", note: "Deleted items can't be put back."),
    t("save-local", "Finder", "Save to this Mac first", "New documents start in a local folder instead of iCloud.", [(global, "NSDocumentSaveNewDocumentsToCloud", .bool(false))]),
    t("full-save", "Finder", "Open the full Save window", "Save windows start large, with folders visible.", [(global, "NSNavPanelExpandedStateForSaveMode", .bool(true)), (global, "NSNavPanelExpandedStateForSaveMode2", .bool(true))]),
    t("quit-finder", "Finder", "Allow quitting Finder", "Adds Quit to Finder's menu. The desktop icons go with it.", [(finder, "QuitMenuItem", .bool(true))], restart: "Finder"),

    t("dock-instant", "Dock and windows", "Open a hidden Dock at once", "No pause when you move the pointer to the edge.", [(dock, "autohide-delay", .double(0)), (dock, "autohide-time-modifier", .double(0.25))], restart: "Dock", note: "Only matters if your Dock hides itself."),
    t("dock-recents", "Dock and windows", "No recent apps in the Dock", "Only the apps you put there and the ones that are open.", [(dock, "show-recents", .bool(false))], restart: "Dock"),
    t("dock-still", "Dock and windows", "No bouncing icons", "Apps stop jumping in the Dock for attention.", [(dock, "no-bouncing", .bool(true))], restart: "Dock"),
    t("dock-launch", "Dock and windows", "No bounce when opening apps", "Icons stay still while an app starts.", [(dock, "launchanim", .bool(false))], restart: "Dock"),
    t("minimize-icon", "Dock and windows", "Minimize into the app's icon", "Minimized windows don't fill the right side of the Dock.", [(dock, "minimize-to-application", .bool(true))], restart: "Dock"),
    t("minimize-scale", "Dock and windows", "Simple minimize effect", "Windows shrink straight down instead of bending.", [(dock, "mineffect", .text("scale"))], restart: "Dock"),
    t("fixed-spaces", "Dock and windows", "Keep desktops in order", "Spaces stay where you put them instead of moving by last use.", [(dock, "mru-spaces", .bool(false))], restart: "Dock"),
    t("group-windows", "Dock and windows", "Group windows by app", "Mission Control keeps each app's windows together.", [(dock, "expose-group-apps", .bool(true))], restart: "Dock"),
    t("instant-windows", "Dock and windows", "Open windows without animation", "New windows appear at once.", [(global, "NSAutomaticWindowAnimationsEnabled", .bool(false))], note: "Each app needs to be reopened."),
    t("tile-gaps", "Dock and windows", "No gaps between tiled windows", "Windows snapped side by side touch each other.", [("com.apple.WindowManager", "EnableTiledWindowMargins", .bool(false))]),
    t("wallpaper-click", "Dock and windows", "Wallpaper clicks do nothing", "Clicking the desktop no longer pushes your windows away.", [("com.apple.WindowManager", "EnableStandardClickToShowDesktop", .bool(false))]),
    t("no-widgets", "Dock and windows", "No widgets on the desktop", "Widgets stay in Notification Center only.", [("com.apple.WindowManager", "StandardHideWidgets", .bool(true))]),
    t("drag-anywhere", "Dock and windows", "Drag windows from anywhere", "Hold Control and Command, then drag any part of a window.", [(global, "NSWindowShouldDragOnGesture", .bool(true))], note: "Each app needs to be reopened."),

    t("shot-shadow", "Screenshots", "No shadow on window shots", "Window screenshots are cropped to the window.", [("com.apple.screencapture", "disable-shadow", .bool(true))]),
    t("shot-preview", "Screenshots", "Skip the floating preview", "Screenshots save at once, without the thumbnail in the corner.", [("com.apple.screencapture", "show-thumbnail", .bool(false))]),
    t("shot-jpg", "Screenshots", "Save as JPG", "Smaller files than PNG, with slightly softer text.", [("com.apple.screencapture", "type", .text("jpg"))]),

    t("spelling", "Typing", "No autocorrect", "macOS stops changing words as you type.", [(global, "NSAutomaticSpellingCorrectionEnabled", .bool(false))]),
    t("quotes", "Typing", "Plain quotes and dashes", "\"Straight quotes\" and -- stay as you typed them, so pasted code works.", [(global, "NSAutomaticQuoteSubstitutionEnabled", .bool(false)), (global, "NSAutomaticDashSubstitutionEnabled", .bool(false))]),
    t("double-space", "Typing", "No full stop from two spaces", "Pressing space twice only types two spaces.", [(global, "NSAutomaticPeriodSubstitutionEnabled", .bool(false))]),
    t("capitals", "Typing", "No automatic capitals", "Sentences start the way you type them.", [(global, "NSAutomaticCapitalizationEnabled", .bool(false))]),
    t("hold-repeat", "Typing", "Hold a key to repeat it", "Holding a letter types it again instead of offering accents.", [(global, "ApplePressAndHoldEnabled", .bool(false))], note: "Each app needs to be reopened."),
    t("fast-repeat", "Typing", "Faster key repeat", "Held keys repeat at the fastest speed System Settings offers, after a shorter wait.", [(global, "KeyRepeat", .int(2)), (global, "InitialKeyRepeat", .int(15))], note: "Takes effect after you log out and in."),

    p("diagnostics", "Don't send diagnostics", "Crash and usage reports stay on this Mac.", Profile.restrictions, "allowDiagnosticSubmission", .bool(false)),
    p("ads", "No personalized Apple ads", "Apple can't use your activity to choose ads in its apps.", Profile.restrictions, "allowApplePersonalizedAdvertising", .bool(false)),
    p("spotlight-web", "Keep Spotlight searches local", "What you type in Spotlight isn't sent out for web results.", Profile.restrictions, "allowSpotlightInternetResults", .bool(false)),
    p("game-center", "Turn off Game Center", "No sign-in prompts, friends or achievements in games.", Profile.restrictions, "allowGameCenter", .bool(false), note: "Games that need Game Center may not save progress."),
    p("lookup", "Keep Look Up local", "Words you look up aren't sent to Apple.", "com.apple.lookup.shared", "LookupSuggestionsDisabled", .bool(true)),
  ]

  public static func find(_ id: String) -> Tweak? { all.first { $0.id == id } }

  private static func app(_ domain: String) -> CFString { domain == global ? kCFPreferencesAnyApplication : domain as CFString }

  public static func current(_ change: Change) -> Any? {
    if change.profile { return Profile.forced(change.key, change.domain) }
    return CFPreferencesCopyValue(change.key as CFString, app(change.domain), kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
  }

  public static func applied(_ tweak: Tweak) -> Bool { tweak.changes.allSatisfy { $0.value.matches(current($0)) } }

  /// Applies a tweak after saving the old values. Undo it from History.
  public static func apply(_ tweak: Tweak, history: History, test: Bool = false) throws {
    guard !tweak.usesProfile else { throw Problem("\(tweak.name) needs a profile.") }
    let old = tweak.changes.map { SavedValue(domain: $0.domain, key: $0.key, old: archive(current($0))) }
    var entry = History.Entry(kind: .tweak, title: tweak.name, detail: "Setting changed", subject: tweak.id, commands: tweak.changes.map(\.words))
    entry.settings = old
    try history.add(entry)
    for change in tweak.changes { write(change.domain, change.key, change.value.object) }
    guard applied(tweak) else {
      for saved in old { write(saved.domain, saved.key, restore(saved.old)) }
      try? history.remove(entry.id)
      throw Problem("macOS didn't accept \(tweak.name.lowercased()), so Endod put the old value back.")
    }
    if !test, let name = tweak.restart { Shell.run("/usr/bin/killall", [name]) }
  }

  /// Puts back what was there before. Without a saved value, the setting returns to the macOS default.
  public static func undo(_ tweak: Tweak, history: History, test: Bool = false) throws {
    let entry = history.latest(tweak.id)
    for change in tweak.changes where !change.profile {
      let saved = entry?.settings.first { $0.domain == change.domain && $0.key == change.key }
      write(change.domain, change.key, saved.flatMap { restore($0.old) })
    }
    if let entry { try history.markUndone(entry.id) }
    if !test, let name = tweak.restart { Shell.run("/usr/bin/killall", [name]) }
  }

  static func write(_ domain: String, _ key: String, _ value: Any?) {
    CFPreferencesSetValue(key as CFString, value as CFPropertyList?, app(domain), kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    CFPreferencesSynchronize(app(domain), kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
  }
  static func archive(_ value: Any?) -> Data? {
    value.flatMap { try? PropertyListSerialization.data(fromPropertyList: ["v": $0], format: .binary, options: 0) }
  }
  static func restore(_ data: Data?) -> Any? {
    data.flatMap { (try? PropertyListSerialization.propertyList(from: $0, format: nil)) as? [String: Any] }?["v"]
  }
}
