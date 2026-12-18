import Foundation
import LocalAuthentication
import Security

/// Asking the person before a change. Touch ID (or the account password) for changes to their own account.
/// Changes that need an administrator get macOS's administrator dialog instead, once, and that approval
/// runs all of the change's administrator commands.
public enum Approval {
  private static let lock = NSLock()
  nonisolated(unsafe) private static var granted: (ref: AuthorizationRef, at: Date)?

  /// Asks for Touch ID or the Mac's password. False when the person cancels or there is no way to ask.
  /// The reason finishes the sentence "Endod is trying to …".
  public static func ask(_ reason: String) -> Bool { local(reason) }

  /// Asks macOS for administrator rights, once. Nil when this way isn't available; false when cancelled.
  static func admin(_ reason: String) -> Bool? {
    var made: AuthorizationRef?
    guard AuthorizationCreate(nil, nil, [], &made) == errAuthorizationSuccess, let ref = made else { return nil }
    switch copyAdmin(ref, prompt: reason) {
    case errAuthorizationSuccess: keep(ref); return true
    case errAuthorizationCanceled, errAuthorizationDenied: AuthorizationFree(ref, []); return false
    default: AuthorizationFree(ref, []); return nil
    }
  }

  /// The approval given in the last two minutes, if any, for running administrator commands without asking again.
  static func recent() -> AuthorizationRef? {
    lock.lock(); defer { lock.unlock() }
    guard let g = granted, Date().timeIntervalSince(g.at) < 120 else { return nil }
    return g.ref
  }

  private static func keep(_ ref: AuthorizationRef) {
    lock.lock(); defer { lock.unlock() }
    if let old = granted?.ref { AuthorizationFree(old, []) }
    granted = (ref, Date())
  }

  private static func copyAdmin(_ ref: AuthorizationRef, prompt: String) -> OSStatus {
    "system.privilege.admin".withCString { right in
      prompt.withCString { text in
        var item = AuthorizationItem(name: right, valueLength: 0, value: nil, flags: 0)
        var note = AuthorizationItem(name: kAuthorizationEnvironmentPrompt, valueLength: strlen(text), value: UnsafeMutableRawPointer(mutating: text), flags: 0)
        return withUnsafeMutablePointer(to: &item) { items in
          withUnsafeMutablePointer(to: &note) { notes in
            var rights = AuthorizationRights(count: 1, items: items)
            var environment = AuthorizationEnvironment(count: 1, items: notes)
            return AuthorizationCopyRights(ref, &rights, &environment, [.interactionAllowed, .extendRights, .preAuthorize], nil)
          }
        }
      }
    }
  }

  /// Touch ID or the account password, for people who can't give administrator rights.
  private static func local(_ reason: String) -> Bool {
    let context = LAContext(), wait = DispatchSemaphore(value: 0)
    final class Answer: @unchecked Sendable { var yes = false }
    let answer = Answer()
    context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { ok, _ in answer.yes = ok; wait.signal() }
    wait.wait()
    return answer.yes
  }

  /// The shell line that runs `script` fully as root. An approved command starts with only its effective user as root;
  /// some tools (the firewall's, for one) also check the real user and refuse. Perl, which ships with macOS, sets both
  /// and then runs the same fixed line. Without Perl it runs as before.
  static func rootLine(_ script: String) -> String {
    let q = Shell.quote(script)
    // Taint mode is on here anyway (the two users differ), so it's asked for always: the same rules in tests and for real.
    // It needs a fixed PATH and a checked argument before it will run anything.
    let perl = "$ENV{PATH} = \"/usr/bin:/bin:/usr/sbin:/sbin\"; delete @ENV{qw(IFS CDPATH ENV BASH_ENV)}; my ($s) = $ARGV[0] =~ /\\A(.*)\\z/s; $< = $>; $( = $); exec \"/bin/sh\", \"-c\", $s"
    return "if [ -x /usr/bin/perl ]; then /usr/bin/perl -T -e '\(perl)' \(q); else /bin/sh -c \(q); fi"
  }

  /// Runs one shell line as administrator with an approval already given. Nil when this way isn't available.
  static func runAsAdmin(_ script: String, with ref: AuthorizationRef) -> Shell.Result? {
    typealias Execute = @convention(c) (AuthorizationRef, UnsafePointer<CChar>, AuthorizationFlags, UnsafePointer<UnsafeMutablePointer<CChar>?>, UnsafeMutablePointer<UnsafeMutablePointer<FILE>?>?) -> OSStatus
    guard let symbol = dlsym(dlopen(nil, RTLD_NOW), "AuthorizationExecuteWithPrivileges") else { return nil }
    let execute = unsafeBitCast(symbol, to: Execute.self)
    // The exit status is printed last, because this way of running gives no other way to read it.
    let line = "( \(rootLine(script)) ) 2>&1; echo \"__endod_status=$?\""
    var pipe: UnsafeMutablePointer<FILE>?
    let status: OSStatus = "-c".withCString { flag in
      line.withCString { body in
        let argv: [UnsafeMutablePointer<CChar>?] = [UnsafeMutablePointer(mutating: flag), UnsafeMutablePointer(mutating: body), nil]
        return argv.withUnsafeBufferPointer { execute(ref, "/bin/sh", [], $0.baseAddress!, &pipe) }
      }
    }
    guard status == errAuthorizationSuccess, let pipe else { return nil }
    var data = Data(), buffer = [UInt8](repeating: 0, count: 4096)
    while true {
      let n = fread(&buffer, 1, buffer.count, pipe)
      if n <= 0 { break }
      data.append(buffer, count: n)
    }
    fclose(pipe)
    var text = String(decoding: data, as: UTF8.self)
    guard let mark = text.range(of: "__endod_status=", options: .backwards) else { return Shell.Result(status: 1, output: text) }
    let code = Int32(text[mark.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)) ?? 1
    text = String(text[..<mark.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
    return Shell.Result(status: code, output: text)
  }
}
