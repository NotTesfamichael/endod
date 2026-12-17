import Darwin
import Foundation
import ObjectiveC

/// Apple Intelligence: what can be turned off, and the models that go with it.
public enum Intelligence {
  public struct Feature: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let detail: String
    /// Switches from Apple's device management reference. Each is set to false.
    let restrictions: [String]
    /// Other settings the profile fixes: domain, key, value while off.
    let settings: [(String, String, Bool)]
    public let models: [String]
    let since: (Int, Int)

    public var keys: [String] { restrictions + settings.map { "\($0.0) \($0.1)" } }
    public var needs: String { "macOS \(since.0).\(since.1) or later" }
    public var available: Bool {
      let v = ProcessInfo.processInfo.operatingSystemVersion
      return (v.majorVersion, v.minorVersion) >= since
    }
  }

  public struct Model: Identifiable, Sendable {
    public let id: String
    public let name: String
    let assetType: String
  }

  public static let models = [
    Model(id: "com.apple.modelcatalog", name: "Language models", assetType: "com.apple.MobileAsset.UAF.FM.GenerativeModels"),
    Model(id: "com.apple.MobileAsset.UAF.FM.Visual", name: "Image models", assetType: "com.apple.MobileAsset.UAF.FM.Visual"),
    Model(id: "com.apple.MobileAsset.UAF.Photos.SpatialPhotosRelive", name: "Spatial photo models", assetType: "com.apple.MobileAsset.UAF.Photos.SpatialPhotosRelive"),
    Model(id: "com.apple.MobileAsset.UAF.Photos.MagicCleanup", name: "Photo clean-up models", assetType: "com.apple.MobileAsset.UAF.Photos.MagicCleanup"),
    Model(id: "com.apple.MobileAsset.UAF.FM.CodeLM", name: "Xcode completion models", assetType: "com.apple.MobileAsset.UAF.FM.CodeLM"),
  ]
  private static let language = models[0].id, image = models[1].id

  public static let all: [Feature] = [
    Feature(id: "siri", name: "Siri", detail: "The assistant, its menu bar icon and listening for its name.", restrictions: ["allowAssistant"], settings: [("com.apple.assistant.support", "Assistant Enabled", false), ("com.apple.Siri", "StatusMenuVisible", false), ("com.apple.Siri", "VoiceTriggerUserEnabled", false)], models: [language], since: (15, 1)),
    Feature(id: "chatgpt", name: "ChatGPT and other services", detail: "Passing your requests to AI services outside Apple.", restrictions: ["allowExternalIntelligenceIntegrations", "allowExternalIntelligenceIntegrationsSignIn"], settings: [], models: [], since: (15, 2)),
    Feature(id: "writing", name: "Writing Tools", detail: "Proofreading, rewriting and summaries wherever you type.", restrictions: ["allowWritingTools"], settings: [], models: [language], since: (15, 1)),
    Feature(id: "genmoji", name: "Genmoji", detail: "New emoji made from a description.", restrictions: ["allowGenmoji"], settings: [], models: [language, image], since: (15, 1)),
    Feature(id: "playground", name: "Image Playground", detail: "Pictures made from a description.", restrictions: ["allowImagePlayground"], settings: [], models: [language, image], since: (15, 1)),
    Feature(id: "mail", name: "Mail summaries and replies", detail: "Short versions of messages and suggested answers.", restrictions: ["allowMailSummary", "allowMailSmartReplies"], settings: [("group.com.apple.mail", "DisableAutomaticMessageSummarization", true), ("group.com.apple.mail", "PersonalizedSmartReplies", false)], models: [language], since: (15, 1)),
    Feature(id: "notifications", name: "Notification summaries", detail: "Stacks of notifications shortened to a line.", restrictions: [], settings: [("group.com.apple.usernoted", "summarize_previews", false)], models: [language], since: (15, 1)),
    Feature(id: "messages", name: "Messages summaries", detail: "Unread chats shortened in the list.", restrictions: [], settings: [("com.apple.MobileSMS", "messageSummarizationEnabled", false)], models: [language], since: (15, 1)),
    Feature(id: "safari", name: "Safari summaries", detail: "Page summaries in Reader.", restrictions: ["allowSafariSummary"], settings: [], models: [language], since: (15, 4)),
    Feature(id: "notes", name: "Notes recording summaries", detail: "Summaries of audio recorded in Notes.", restrictions: ["allowNotesTranscriptionSummary"], settings: [], models: [language], since: (15, 3)),
    Feature(id: "predictions", name: "Typing predictions", detail: "Gray text that guesses your next words.", restrictions: [], settings: [(".GlobalPreferences", "NSAutomaticInlinePredictionEnabled", false)], models: [], since: (15, 1)),
    Feature(id: "spatial", name: "Spatial photos", detail: "Flat photos turned into 3D.", restrictions: [], settings: [("com.apple.spatialphotosrelive", "LocallyDisabled", true)], models: [models[2].id], since: (26, 0)),
    Feature(id: "cleanup", name: "Photo clean-up", detail: "Erasing objects from photos.", restrictions: [], settings: [], models: [models[3].id], since: (15, 1)),
    Feature(id: "xcode", name: "Xcode completion", detail: "Code suggestions made on this Mac.", restrictions: [], settings: [], models: [models[4].id], since: (15, 1)),
  ]
  public static var features: [Feature] { all.filter(\.available) }

  // MARK: - State, always read from macOS

  public enum State: Sendable { case on, off }

  /// Off means every switch is fixed by a profile, or, for a feature with no switch, its download is blocked.
  public static func state(_ feature: Feature) -> State {
    if feature.keys.isEmpty { return feature.models.allSatisfy(blocked) ? .off : .on }
    let a = feature.restrictions.allSatisfy { Profile.forced($0, Profile.restrictions) as? Bool == false }
    let b = feature.settings.allSatisfy { Profile.forced($0.1, $0.0) as? Bool == $0.2 }
    return a && b ? .off : .on
  }

  static func blocked(_ model: String) -> Bool {
    guard let type = models.first(where: { $0.id == model })?.assetType else { return false }
    return Profile.forced(Profile.downloadKey(type), Profile.assets) != nil
  }

  /// Models no feature needs any more, given the features that are off.
  public static func unused(off: Set<String>) -> [Model] {
    models.filter { model in
      let users = features.filter { $0.models.contains(model.id) }
      return !users.isEmpty && users.allSatisfy { off.contains($0.id) }
    }
  }

  // MARK: - Models

  public struct ModelState: Identifiable, Sendable {
    public var id: String { model.id }
    public let model: Model
    /// Size the asset service reports, or nil when it doesn't answer.
    public let bytes: Int64?
    /// Model folders macOS still keeps although its service no longer lists them.
    public let waiting: Int
  }

  public static func modelStates() -> [ModelState] {
    let used = Set(features.flatMap(\.models))
    let listed = AssetService.inventory()
    return models.filter { used.contains($0.id) }.map { state($0, listed) }
  }

  private static func state(_ model: Model, _ listed: [String: Int64]?) -> ModelState {
    // No status for a set means nothing of it is downloaded, as long as the service answers at all.
    let bytes = AssetService.bytes(model.id) ?? listed.map { $0[model.assetType] ?? 0 }
    return ModelState(model: model, bytes: bytes, waiting: bytes == 0 ? foldersLeft(model.assetType) : 0)
  }

  /// The folder is locked, but the number of links shows how many model folders it still has.
  static func foldersLeft(_ type: String) -> Int {
    let path = "/System/Library/AssetsV2/" + type.replacingOccurrences(of: ".", with: "_") + "/purpose_auto"
    var info = stat()
    return lstat(path, &info) == 0 ? max(0, Int(info.st_nlink) - 2) : 0
  }

  public struct Deletion: Sendable {
    public var freed: Int64 = 0
    public var left: Int64 = 0
    public var problems: [String] = []
    public var waiting: [String] = []
    public var summary: String {
      var lines: [String] = []
      if freed > 0 { lines.append("\(size(freed)) of models deleted.") }
      if left > 0 { lines.append("\(size(left)) is still there.") }
      if !waiting.isEmpty { lines.append("macOS has released \(waiting.joined(separator: " and ").lowercased()), and clears the files by itself.") }
      if lines.isEmpty && problems.isEmpty { lines.append("There are no models left to delete.") }
      return (lines + problems).joined(separator: " ")
    }
  }

  /// Asks Apple's asset service to delete the models, then measures again. Features and downloads
  /// should be off first, or macOS fetches the models again.
  public static func delete(_ list: [Model]) -> Deletion {
    var out = Deletion()
    for model in list {
      guard AssetService.assetType(model.id) == model.assetType else {
        out.problems.append("\(model.name) are stored differently on this macOS version, so Endod left them alone.")
        continue
      }
      let start = state(model, AssetService.inventory())
      let before = start.bytes ?? 0
      if before > 0 || start.waiting > 0 || start.bytes == nil {
        var problem = AssetService.reset(model.id)
        // Something may be using the models for a moment.
        for pause in [4.0, 12.0] where problem != nil { Thread.sleep(forTimeInterval: pause); problem = AssetService.reset(model.id) }
        if let problem { out.problems.append("\(model.name): \(problem)") }
      }
      let end = state(model, AssetService.inventory())
      let after = end.bytes ?? before
      out.freed += max(0, before - after)
      out.left += after
      if end.waiting > 0 { out.waiting.append(model.name) }
    }
    return out
  }
}

/// The part of macOS that stores AI models. It's a private Apple service, so every step checks that
/// the piece it needs exists on this version and reports plainly when it doesn't.
enum AssetService {
  private static let loaded =
    dlopen("/System/Library/PrivateFrameworks/UnifiedAssetFramework.framework/UnifiedAssetFramework", RTLD_NOW) != nil

  @objc private protocol Calls {
    @objc(operationWithConfig:completion:)
    func operation(_ config: NSDictionary, completion: @escaping (NSError?) -> Void)
  }

  private static func classMethod<T>(_ type: String, _ name: String, as: T.Type) -> (AnyClass, Selector, T)? {
    guard loaded, let cls: AnyClass = NSClassFromString(type) else { return nil }
    let selector = NSSelectorFromString(name)
    guard let method = class_getClassMethod(cls, selector) else { return nil }
    return (cls, selector, unsafeBitCast(method_getImplementation(method), to: T.self))
  }

  static func assetType(_ set: String) -> String? {
    guard let cls = loaded ? NSClassFromString("UAFConfigurationManager") as? NSObject.Type : nil else { return nil }
    let make = NSSelectorFromString("defaultManager"), get = NSSelectorFromString("getAssetSet:")
    let type = NSSelectorFromString("autoAssetType")
    guard cls.responds(to: make), let manager = cls.perform(make)?.takeUnretainedValue() as? NSObject,
      manager.responds(to: get), let found = manager.perform(get, with: set)?.takeUnretainedValue() as? NSObject,
      found.responds(to: type)
    else { return nil }
    return found.perform(type)?.takeUnretainedValue() as? String
  }

  static func bytes(_ set: String) -> Int64? {
    typealias Status = @convention(c) (AnyClass, Selector, NSString, UnsafeMutablePointer<NSError?>?) -> Unmanaged<NSObject>?
    typealias Bytes = @convention(c) (NSObject, Selector) -> Int64
    guard let (cls, selector, call) = classMethod("UAFAutoAssetManager", "latestStatusForClients:error:", as: Status.self),
      let status = call(cls, selector, set as NSString, nil)?.takeUnretainedValue()
    else { return nil }
    let read = NSSelectorFromString("downloadedFilesystemBytes")
    guard status.responds(to: read), let method = class_getInstanceMethod(type(of: status), read) else { return nil }
    let n = unsafeBitCast(method_getImplementation(method), to: Bytes.self)(status, read)
    return n >= 0 ? n : nil
  }

  /// What the service says is on disk, by asset type.
  static func inventory() -> [String: Int64]? {
    typealias Info = @convention(c) (AnyClass, Selector, UnsafeMutablePointer<NSError?>?) -> Unmanaged<AnyObject>?
    guard let (cls, selector, call) = classMethod("UAFAssetSetManager", "generateInformationWithError:", as: Info.self) else { return nil }
    var answer: Any? = call(cls, selector, nil)?.takeUnretainedValue()
    if let text = answer as? String { answer = try? JSONSerialization.jsonObject(with: Data(text.utf8)) }
    guard let assets = (answer as? [String: Any])?["SystemAssets"] as? [[String: Any]] else { return nil }
    var sizes: [String: Int64] = [:]
    for asset in assets where (asset["isPresentOnDevice"] as? NSNumber)?.boolValue == true {
      guard let data = asset["metadata"] as? [String: Any], let type = data["AssetType"] as? String else { continue }
      let bytes = data["_UnarchivedSize"] ?? data["com.apple.UnifiedAssetFramework.UnarchivedSize"]
      sizes[type, default: 0] += (bytes as? NSNumber)?.int64Value ?? (bytes as? String).flatMap(Int64.init) ?? 0
    }
    return sizes
  }

  /// Deletes one set. Returns nil when the service accepted, or the reason it didn't.
  static func reset(_ set: String) -> String? {
    guard !set.isEmpty else { return "No models were named." }
    var answer = send(set, to: "com.apple.siri.uaf.subscription.service")
    if case .refused = answer { answer = send(set, to: "com.apple.siri.uaf.service") }
    switch answer {
    case .done: return nil
    case .refused: return "this macOS version doesn't let apps delete them."
    case .silent: return "macOS didn't answer. Restart your Mac and try again."
    case .failed(let error):
      return error.userInfo["currentLockUsage"] != nil || error.localizedDescription.contains("lock")
        ? "macOS is using them right now. Restart your Mac and try again." : error.localizedDescription
    }
  }

  private enum Answer { case done, refused, silent, failed(NSError) }

  private static func send(_ set: String, to service: String) -> Answer {
    let name = NSSelectorFromString("defaultInterface")
    guard let cls = loaded ? NSClassFromString("UAFXPCProxyServiceInterface") as? NSObject.Type : nil, cls.responds(to: name),
      let interface = cls.perform(name)?.takeUnretainedValue() as? NSXPCInterface
    else { return .refused }
    let operation = NSSelectorFromString("operationWithConfig:completion:")
    let known = [true, false].contains { protocol_getMethodDescription(interface.protocol, operation, $0, true).name != nil }
    guard known else { return .refused }
    let connection = NSXPCConnection(machServiceName: service)
    connection.remoteObjectInterface = interface
    connection.resume()
    defer { connection.invalidate() }
    let done = DispatchSemaphore(value: 0)
    let lock = NSLock()
    var answer: Answer?
    func finish(_ error: NSError?) {
      lock.lock(); defer { lock.unlock() }
      guard answer == nil else { return }
      if let error {
        let refused = error.domain == NSCocoaErrorDomain
          && [NSXPCConnectionInterrupted, NSXPCConnectionInvalid].contains(error.code)
        answer = refused ? .refused : .failed(error)
      } else { answer = .done }
      done.signal()
    }
    let proxy = connection.remoteObjectProxyWithErrorHandler { finish($0 as NSError) } as AnyObject
    unsafeBitCast(proxy, to: Calls.self).operation(["Operation": "ResetAssetSets", "AssetSets": [set]]) { finish($0) }
    _ = done.wait(timeout: .now() + 120)
    lock.lock(); defer { lock.unlock() }
    return answer ?? .silent
  }
}
