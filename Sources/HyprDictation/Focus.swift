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

  private func sameField(_ current: Focus?) -> Bool {
    guard let current, !secure, !current.secure, current.pid == pid,
      let window, let otherWindow = current.window, let field, let otherField = current.field
    else { return false }
    return CFEqual(window, otherWindow) && CFEqual(field, otherField)
  }

  package func matches(_ current: Focus?) -> Bool {
    sameField(current) && selection == current?.selection
  }

  /// macOS reports the new caret in UTF-16 units, relative to the start of any replacement.
  package func confirmsPaste(_ text: String, in current: Focus?) -> Bool {
    guard sameField(current), let selection, let caret = current?.selection,
      selection.location >= 0, selection.location != NSNotFound, caret.length == 0,
      caret.location != NSNotFound, caret.location > selection.location
    else { return false }
    return caret.location - selection.location == text.utf16.count
  }
}

package enum Insertion: Equatable {
  case direct, paste, manual

  @MainActor package func deliver(write: () -> AXError, paste: () async -> Bool) async -> Bool {
    switch self {
    case .direct:
      switch write() {
      case .success: return true
      case .attributeUnsupported, .notImplemented: return await paste()
      default: return false
      }
    case .paste: return await paste()
    case .manual: return false
    }
  }

  package static func method(
    role: String, editable: Bool?, writableSelection: Bool, webEditor: Bool = false,
    insertionPoint: Bool = false
  ) -> Self {
    guard editable != false else { return .manual }
    if writableSelection { return webEditor ? .paste : .direct }
    if editable == true || insertionPoint
      || [kAXTextAreaRole, kAXTextFieldRole, kAXComboBoxRole].contains(role)
    {
      return .paste
    }
    return .manual
  }
}
