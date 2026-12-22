import ApplicationServices
import Foundation

package struct Focus {
  package let pid: pid_t
  package let window: AXUIElement?
  package let field: AXUIElement?
  package let selection: NSRange?
  package let secure: Bool

  package init(
    pid: pid_t, window: AXUIElement?, field: AXUIElement?, selection: NSRange?, secure: Bool
  ) {
    self.pid = pid
    self.window = window
    self.field = field
    self.selection = selection
    self.secure = secure
  }

  package func matches(_ current: Focus?) -> Bool {
    guard let current, !secure, !current.secure, current.pid == pid,
      let window, let otherWindow = current.window, let field, let otherField = current.field
    else { return false }
    return CFEqual(window, otherWindow) && CFEqual(field, otherField)
      && selection == current.selection
  }
}

package enum Insertion: Equatable {
  case direct, paste, manual

  package static func method(role: String, editable: Bool?, writableSelection: Bool) -> Self {
    guard editable != false else { return .manual }
    if writableSelection { return .direct }
    if editable == true || [kAXTextAreaRole, kAXTextFieldRole, kAXComboBoxRole].contains(role) {
      return .paste
    }
    return .manual
  }
}
