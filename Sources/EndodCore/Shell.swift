import Darwin
import Foundation

public enum Shell {
  public struct Result: Sendable {
    public let status: Int32
    public let output: String
    public var ok: Bool { status == 0 }
  }

  /// Runs a program directly, never through a shell. Stops it after the time limit.
  @discardableResult
  public static func run(_ program: String, _ arguments: [String], limit: TimeInterval = 60) -> Result {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: program)
    process.arguments = arguments
    var environment = ProcessInfo.processInfo.environment
    environment["PATH"] = searchPath.joined(separator: ":")
    environment["HOMEBREW_NO_AUTO_UPDATE"] = "1"
    environment["HOMEBREW_NO_ENV_HINTS"] = "1"
    process.environment = environment
    process.currentDirectoryURL = URL(fileURLWithPath: "/")
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = pipe
    process.standardInput = FileHandle.nullDevice
    do { try process.run() } catch { return Result(status: -1, output: error.localizedDescription) }
    let timer = DispatchWorkItem { process.terminate() }
    DispatchQueue.global().asyncAfter(deadline: .now() + limit, execute: timer)
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    timer.cancel()
    return Result(
      status: process.terminationReason == .exit ? process.terminationStatus : -2,
      output: String(decoding: data, as: UTF8.self).trimmed)
  }

  /// Apps opened from the Dock don't get the Terminal's PATH, so look where tools usually are.
  static let searchPath: [String] = {
    var folders = [
      "/opt/homebrew/bin", "/usr/local/bin", "/usr/local/go/bin", home + "/.bun/bin", home + "/.deno/bin",
      home + "/.cargo/bin", home + "/go/bin", home + "/.local/bin", home + "/Library/pnpm", home + "/.volta/bin",
    ]
    let nvm = home + "/.nvm/versions/node"
    let versions = ((try? FileManager.default.contentsOfDirectory(atPath: nvm)) ?? [])
      .sorted { $0.compare($1, options: .numeric) == .orderedDescending }
    folders += versions.prefix(1).map { nvm + "/\($0)/bin" }
    return folders + ["/usr/bin", "/bin", "/usr/sbin", "/sbin"]
  }()

  public static func find(_ tool: String) -> String? {
    if tool.hasPrefix("/") { return access(tool, X_OK) == 0 ? tool : nil }
    return searchPath.map { $0 + "/" + tool }.first { access($0, X_OK) == 0 }
  }

  /// Quotes one argument for /bin/sh.
  static func quote(_ text: String) -> String {
    "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'"
  }

  /// Runs fixed commands as administrator after one macOS password prompt. Nothing stays installed.
  static func admin(_ commands: [[String]], reason: String) -> Result {
    let script = commands.map { $0.map(quote).joined(separator: " ") }.joined(separator: " && ")
    if getuid() == 0 { return run("/bin/sh", ["-c", script]) }
    // With Touch ID turned on for sudo, a fingerprint approves the change and nothing else asks.
    if Guard.touchForSudo {
      let result = run("/usr/bin/sudo", ["/bin/sh", "-c", script], limit: 300)
      let refused = ["a terminal is required", "a password is required", "no password was provided", "incorrect password"].contains { result.output.contains($0) }
      return refused ? Result(status: 1, output: "You didn't confirm with Touch ID, so nothing changed.") : result
    }
    // Use the approval just given (Touch ID or password), so macOS doesn't ask a second time.
    if let ref = Approval.recent(), let result = Approval.runAsAdmin(script, with: ref) { return result }
    if Approval.recent() == nil, let yes = Approval.admin(reason) {
      guard yes else { return Result(status: 1, output: "You cancelled the password prompt, so nothing changed.") }
      if let ref = Approval.recent(), let result = Approval.runAsAdmin(script, with: ref) { return result }
    }
    // The older way, with macOS's own password prompt, if the one above isn't available.
    func literal(_ text: String) -> String {
      "\"" + text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }
    let result = run(
      "/usr/bin/osascript",
      ["-e", "do shell script \(literal(script)) with prompt \(literal(reason)) with administrator privileges"],
      limit: 300)
    if result.output.contains("(-128)") {
      return Result(status: result.status, output: "You cancelled the password prompt, so nothing changed.")
    }
    return result
  }
}

/// Something went wrong, in words for the person using the app.
public struct Problem: Error, LocalizedError, Equatable {
  public let text: String
  public init(_ text: String) { self.text = text }
  public var errorDescription: String? { text }
}

public enum CommandTool {
  /// Links the command into /usr/local/bin, after one password prompt. Returns a problem, if any.
  public static func install(_ tool: String) -> String? {
    guard access(tool, X_OK) == 0 else { return "Endod can't find its own command." }
    let answer = Shell.admin([["/bin/mkdir", "-p", "/usr/local/bin"], ["/bin/ln", "-sf", tool, "/usr/local/bin/endod"]], reason: "Endod wants to add the endod command.")
    return answer.ok ? nil : answer.output
  }
}
