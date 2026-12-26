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

  func check(_ current: Focus?) -> FieldReport.Check {
    guard let current else { return .unavailable }
    guard !secure, !current.secure else { return .protectedField }
    guard current.pid == pid else { return .appChanged }
    guard let window, let otherWindow = current.window else { return .missingWindow }
    guard CFEqual(window, otherWindow) else { return .windowChanged }
    guard let field, let otherField = current.field else { return .missingField }
    guard CFEqual(field, otherField) else { return .fieldChanged }
    return selection == current.selection ? .matched : .selectionChanged
  }

  package func matches(_ current: Focus?) -> Bool {
    check(current) == .matched
  }

  package func confirmsPaste(_ text: String, in current: Focus?) -> Bool {
    confirmation(text, in: current) == .confirmed
  }

  /// macOS reports the new caret in UTF-16 units, relative to the start of any replacement.
  func confirmation(_ text: String, in current: Focus?) -> FieldReport.Confirmation {
    switch check(current) {
    case .matched, .selectionChanged: break
    default: return .focusChanged
    }
    guard let selection, let caret = current?.selection, selection.location >= 0,
      selection.location != NSNotFound, caret.location != NSNotFound
    else { return .noCaret }
    if caret == selection { return .unchanged }
    guard caret.length == 0, caret.location > selection.location,
      caret.location - selection.location == text.utf16.count
    else { return .unexpectedCaret }
    return .confirmed
  }

  @MainActor func verify(_ current: Focus?, diagnostics: FieldDiagnostics?) -> Bool {
    let result = check(current)
    guard result != .matched else { return true }
    diagnostics?.report.focus = result
    diagnostics?.report.issue = .focusChanged
    return false
  }
}

package enum Insertion: Equatable {
  case direct, paste, manual

  @MainActor package func deliver(
    diagnostics: FieldDiagnostics? = nil, write: () -> AXError, paste: () async -> Bool
  ) async -> Bool {
    switch self {
    case .direct:
      diagnostics?.report.method = .direct
      let result = write()
      if result == .success { return true }
      diagnostics?.report.axError = result.rawValue
      if result == .attributeUnsupported || result == .notImplemented {
        diagnostics?.report.method = .paste
        return await paste()
      }
      diagnostics?.report.issue = .directWriteFailed
      return false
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
