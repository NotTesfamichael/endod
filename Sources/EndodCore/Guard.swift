import AppKit
import Foundation

/// Checks the protection already built into macOS. Reads status only.
public enum Guard {
  public struct Check: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let detail: String
    public let what: String
    public let good: Bool?
    public let label: String
    public let command: String
    public let answer: String
    public let fix: String
    public var keys: [(String, String, Bool)] = []
  }

  public static func run() -> [Check] {
    var results = [Check?](repeating: nil, count: 6)
    let lock = NSLock()
    let jobs: [() -> Check] = [vault, sip, gatekeeper, firewall, malware, ssh]
    DispatchQueue.concurrentPerform(iterations: jobs.count) { i in
      let check = jobs[i]()
      lock.lock(); results[i] = check; lock.unlock()
    }
    return results.compactMap { $0 }
  }

  private static func ask(_ program: String, _ arguments: [String], yes: String, no: String) -> (Bool?, String) {
    let text = Shell.run(program, arguments, limit: 15).output
    let first = text.split(separator: "\n").first.map(String.init) ?? "No answer"
    return (text.contains(yes) ? true : text.contains(no) ? false : nil, first)
  }
  private static func word(_ good: Bool?) -> String { good == nil ? "Unknown" : good! ? "On" : "Off" }

  private static func vault() -> Check {
    let (ok, text) = ask("/usr/bin/fdesetup", ["status"], yes: "FileVault is On", no: "FileVault is Off")
    return Check(id: "filevault", name: "FileVault", detail: ok == false ? "Your disk isn't encrypted" : "Your disk is encrypted", what: "If someone takes this Mac, they can't read the disk without your password.", good: ok, label: word(ok), command: "fdesetup status", answer: text, fix: "System Settings, Privacy & Security, FileVault")
  }
  private static func sip() -> Check {
    let (ok, text) = ask("/usr/bin/csrutil", ["status"], yes: "status: enabled", no: "status: disabled")
    return Check(id: "sip", name: "System Integrity Protection", detail: ok == false ? "System files can be changed" : "macOS system files are locked", what: "Stops every app, even with your password, from changing macOS itself.", good: ok, label: word(ok), command: "csrutil status", answer: text, fix: "Start in Recovery and run csrutil enable")
  }
  private static func gatekeeper() -> Check {
    let (ok, text) = ask("/usr/sbin/spctl", ["--status"], yes: "assessments enabled", no: "assessments disabled")
    return Check(id: "gatekeeper", name: "Gatekeeper", detail: ok == false ? "Unknown apps open without a check" : "Unknown apps are checked before they open", what: "Blocks apps that Apple hasn't checked, or that were changed after signing.", good: ok, label: word(ok), command: "spctl --status", answer: text, fix: "System Settings, Privacy & Security")
  }
  private static let wall = "/usr/libexec/ApplicationFirewall/socketfilterfw"
  private static func firewall() -> Check {
    let (ok, text) = ask(wall, ["--getglobalstate"], yes: "enabled", no: "disabled")
    return Check(id: "firewall", name: "Firewall", detail: ok == false ? "Incoming connections aren't filtered" : "Incoming connections are filtered", what: "Decides which apps other devices on your network can reach.", good: ok, label: word(ok), command: "socketfilterfw --getglobalstate", answer: text, fix: "System Settings, Network, Firewall")
  }
  private static func malware() -> Check {
    let path = "/Library/Apple/System/Library/CoreServices/XProtect.bundle/Contents/Info.plist"
    let version = (NSDictionary(contentsOfFile: path) as? [String: Any])?["CFBundleShortVersionString"] as? String
    var info = stat()
    let days = lstat(path, &info) == 0 ? Int(Date().timeIntervalSince1970 - Double(info.st_ctimespec.tv_sec)) / 86400 : nil
    let ok = version == nil ? nil : (days ?? 0) < 120
    return Check(id: "xprotect", name: "XProtect", detail: ok == false ? "No new malware rules for \(days ?? 0) days" : "Malware rules are installed", what: "Apple's own malware list. macOS updates it by itself.", good: ok, label: ok == nil ? "Unknown" : ok! ? "Current" : "Old", command: "Version in XProtect.bundle", answer: version.map { "Version \($0), updated \(days.map { $0 == 0 ? "today" : plural($0, "day") + " ago" } ?? "")" } ?? "No answer", fix: "System Settings, General, Software Update")
  }
  private static func ssh() -> Check {
    let folder = home + "/.ssh"
    let names = ((try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []).filter { !$0.hasPrefix(".") }.sorted()
    let keys = names.map { name -> (String, String, Bool) in
      var info = stat()
      guard stat(folder + "/" + name, &info) == 0, info.st_mode & S_IFMT == S_IFREG else { return (name, "Not a file", true) }
      let publicFile = name.hasSuffix(".pub") || ["config", "known_hosts", "known_hosts.old", "authorized_keys"].contains(name)
      let open = info.st_mode & 0o077 != 0
      return (name, publicFile ? "Settings or public" : open ? "Others can read it" : "Only you", publicFile || !open)
    }
    let bad = keys.filter { !$0.2 }
    var check = Check(id: "ssh", name: "SSH keys", detail: names.isEmpty ? "No keys on this Mac" : bad.isEmpty ? "Private keys are readable only by you" : "\(plural(bad.count, "key")) can be read by others", what: "Looks at who can read the files in ~/.ssh. Endod never opens them.", good: bad.isEmpty, label: names.isEmpty ? "None" : bad.isEmpty ? "Private" : "Check", command: "stat ~/.ssh", answer: "", fix: "Run chmod 600 on the key")
    check.keys = keys
    return check
  }

  public static func turnOnFirewall(history: History = .shared) throws {
    let answer = Shell.admin([[wall, "--setglobalstate", "on"]], reason: "Endod wants to turn on the macOS firewall.")
    guard answer.ok else { throw Problem(answer.output) }
    guard firewall().good == true else { throw Problem("macOS didn't turn the firewall on. Use System Settings, Network, Firewall.") }
    try history.add(.init(kind: .security, title: "Firewall", detail: "Turned on", commands: ["socketfilterfw --setglobalstate on"]))
  }
}
