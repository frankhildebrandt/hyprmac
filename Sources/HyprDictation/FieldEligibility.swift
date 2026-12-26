import AppKit

extension FieldReader {
  private static let protected = NSAccessibility.Attribute.containsProtectedContent.rawValue
  private static let keys = [
    kAXRoleAttribute, kAXFocusedAttribute, kAXEnabledAttribute, kAXWindowAttribute,
    "AXEditable", kAXIsEditableAttribute, kAXSubroleAttribute, protected,
    kAXNumberOfCharactersAttribute,
    kAXSelectedTextRangeAttribute, kAXSelectedTextRangesAttribute,
  ]

  /// A web editor can be a focused group. A document or a caret alone is never sufficient.
  func contextRefusal(
    _ field: AXUIElement, in window: AXUIElement, selection: NSRange,
    diagnostics: FieldDiagnostics?
  ) -> FieldReport.Context? {
    guard let info = metadata(field), let role = info[kAXRoleAttribute] as? String else {
      return .metadataUnavailable
    }
    diagnostics?.report.role = FieldReport.Role(rawValue: role) ?? .other
    guard [kAXTextAreaRole, kAXTextFieldRole, kAXComboBoxRole, kAXGroupRole].contains(role)
    else { return .ineligible }
    guard info[kAXFocusedAttribute] === kCFBooleanTrue else { return .focusChanged }
    guard info[kAXEnabledAttribute] === kCFBooleanTrue else { return .disabled }
    guard let count = info[kAXNumberOfCharactersAttribute],
      CFGetTypeID(count) == CFNumberGetTypeID(),
      let length = count as? Int, length >= selection.location, length != NSNotFound
    else { return .invalidLength }
    guard field.range(from: info[kAXSelectedTextRangeAttribute]) == selection else {
      return .selectionChanged
    }
    if let owner = info[kAXWindowAttribute], !CFEqual(owner, window) { return .focusChanged }
    if let raw = info[kAXSubroleAttribute] {
      guard let subrole = raw as? String else { return .metadataUnavailable }
      if subrole == kAXSecureTextFieldSubrole { return .protectedField }
    }
    if let value = info[Self.protected], value !== kCFBooleanFalse { return .protectedField }
    if let raw = info[kAXSelectedTextRangesAttribute] {
      guard let ranges = raw as? [CFTypeRef], ranges.count == 1,
        field.range(from: ranges[0]) == selection
      else { return .selectionChanged }
    }
    let editable = [info["AXEditable"], info[kAXIsEditableAttribute]].compactMap { $0 }
    let allowed = editable.isEmpty ? writable(field) : editable.allSatisfy { $0 === kCFBooleanTrue }
    return allowed ? nil : .notEditable
  }

  /// AX can report unsupported optional attributes as either CFNull or an embedded error.
  private func metadata(_ field: AXUIElement) -> [String: CFTypeRef]? {
    guard let values = attributes(field, Self.keys), values.count == Self.keys.count else {
      return nil
    }
    var info: [String: CFTypeRef] = [:]
    for (key, value) in zip(Self.keys, values) {
      if value === kCFNull { continue }
      if CFGetTypeID(value) == AXValueGetTypeID(), AXValueGetType(value as! AXValue) == .axError {
        var error = AXError.failure
        guard AXValueGetValue(value as! AXValue, .axError, &error), error == .attributeUnsupported
        else { return nil }
        continue
      }
      info[key] = value
    }
    return info
  }
}
