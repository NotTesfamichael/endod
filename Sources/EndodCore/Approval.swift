import Foundation
import LocalAuthentication

public enum Approval {
  /// Asks for Touch ID or the Mac's password. False when the person cancels or there is no way to ask.
  public static func ask(_ reason: String) -> Bool {
    let context = LAContext(), wait = DispatchSemaphore(value: 0)
    final class Answer: @unchecked Sendable { var yes = false }
    let answer = Answer()
    context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { ok, _ in answer.yes = ok; wait.signal() }
    wait.wait()
    return answer.yes
  }
}
