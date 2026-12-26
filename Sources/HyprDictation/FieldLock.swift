import AppKit
import Carbon

/// A dictation belongs to the field where it began, not to the field that has the focus now.
extension Target {
  package func hasFocus(_ focused: Target?) -> Bool {
    var check = focus.check(focused?.focus)
    if check == .matched && focused?.bundle != bundle { check = .appChanged }
    diagnostics?.report.focus = check
    return check == .matched
  }

  /// A protected field in front blocks the delivery, because the user may be entering a password.
  package func remainsAvailable(focused: Target?, reachable: (Target) -> Bool) -> Bool {
    if hasFocus(focused) { return true }
    guard focused?.focus.secure != true, reachable(self) else { return false }
    diagnostics?.report.focus = .background
    return true
  }

  package var isReachable: Bool {
    guard let field = focus.field,
      AXUIElementSetMessagingTimeout(field, 0.25) == .success
    else { return false }
    defer { AXUIElementSetMessagingTimeout(field, 0) }
    return isReachable(secure: IsSecureEventInputEnabled()) { $0.attribute($1) }
  }

  /// Ask the field itself. The field must still exist in its window with an unchanged selection.
  package func isReachable(
    secure: Bool, attribute: (AXUIElement, String) -> CFTypeRef?
  ) -> Bool {
    guard !secure, !focus.secure, let field = focus.field, let window = focus.window,
      attribute(field, kAXRoleAttribute) != nil,
      attribute(field, kAXSubroleAttribute) as? String != kAXSecureTextFieldSubrole
    else { return false }
    if let owner = attribute(field, kAXWindowAttribute), !CFEqual(owner, window) { return false }
    return field.range(from: attribute(field, kAXSelectedTextRangeAttribute)) == focus.selection
  }
}
