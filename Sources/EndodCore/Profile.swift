import AppKit
import Foundation

/// One configuration profile holds every setting macOS only accepts that way. The user approves it
/// in System Settings, and removing it there undoes all of it.
public enum Profile {
  public static let identifier = "app.endod.settings"
  static let restrictions = "com.apple.applicationaccess"
  static let assets = "com.apple.MobileAsset"
  public static let file = home + "/Downloads/Endod settings.mobileconfig"

  static func downloadKey(_ type: String) -> String { "DownloadServerBaseURLOverride-" + type }

  /// A setting's value, but only when a profile fixes it.
  static func forced(_ key: String, _ domain: String) -> Any? {
    let app = domain == ".GlobalPreferences" ? kCFPreferencesAnyApplication : domain as CFString
    guard CFPreferencesAppValueIsForced(key as CFString, app) else { return nil }
    return CFPreferencesCopyAppValue(key as CFString, app)
  }

  public static func refresh() {
    for domain in [restrictions, assets] { CFPreferencesAppSynchronize(domain as CFString) }
    CFPreferencesAppSynchronize(kCFPreferencesAnyApplication)
  }

  /// Builds the profile for the features that should be off and the tweaks that need it.
  public static func build(aiOff: Set<String>, tweaks: Set<String>) throws -> Data {
    var limits: [String: Any] = [:]
    var fixed: [String: [String: Any]] = [:]
    for feature in Intelligence.features where aiOff.contains(feature.id) {
      for key in feature.restrictions { limits[key] = false }
      for (domain, key, value) in feature.settings { fixed[domain, default: [:]][key] = value }
    }
    for model in Intelligence.unused(off: aiOff) {
      // A folder that doesn't exist on Apple's own server, so a download fails straight away.
      fixed[assets, default: [:]][downloadKey(model.assetType)] = "https://updates.cdn-apple.com/endod-blocked/"
    }
    for tweak in Tweaks.all where tweaks.contains(tweak.id) {
      for change in tweak.changes where change.profile {
        if change.domain == restrictions { limits[change.key] = change.value.object }
        else { fixed[change.domain, default: [:]][change.key] = change.value.object }
      }
    }
    var payloads: [[String: Any]] = []
    func payload(_ type: String, _ name: String, _ content: [String: Any]) {
      payloads.append(content.merging([
        "PayloadType": type, "PayloadVersion": 1, "PayloadIdentifier": identifier + "." + name,
        "PayloadUUID": UUID().uuidString, "PayloadDisplayName": "Endod: " + name,
      ]) { _, new in new })
    }
    if !limits.isEmpty { payload(restrictions, "restrictions", limits) }
    if !fixed.isEmpty {
      payload("com.apple.ManagedClient.preferences", "preferences", ["PayloadContent": fixed.mapValues { ["Forced": [["mcx_preference_settings": $0]]] }])
    }
    guard !payloads.isEmpty else { throw Problem("Nothing needs a profile.") }
    return try PropertyListSerialization.data(fromPropertyList: [
      "PayloadType": "Configuration", "PayloadVersion": 1, "PayloadIdentifier": identifier,
      "PayloadUUID": UUID().uuidString, "PayloadDisplayName": "Endod settings", "PayloadScope": "System",
      "PayloadDescription": "Settings you chose in Endod. Remove this profile to undo all of them.",
      "PayloadRemovalDisallowed": false, "PayloadContent": payloads,
    ], format: .xml, options: 0)
  }

  /// Saves the profile and opens it, so System Settings can ask the user to approve it.
  public static func offer(aiOff: Set<String>, tweaks: Set<String>) throws {
    let data = try build(aiOff: aiOff, tweaks: tweaks)
    try data.write(to: URL(fileURLWithPath: file), options: .atomic)
    NSWorkspace.shared.open(URL(fileURLWithPath: file))
    openSettings()
  }

  public static func openSettings() {
    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Profiles-Settings.extension")!)
  }
}
