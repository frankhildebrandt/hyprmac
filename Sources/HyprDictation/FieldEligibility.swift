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
  func editable(_ field: AXUIElement, in window: AXUIElement, selection: NSRange) -> Bool {
    guard let info = metadata(field), let role = info[kAXRoleAttribute] as? String,
      [kAXTextAreaRole, kAXTextFieldRole, kAXComboBoxRole, kAXGroupRole].contains(role),
      info[kAXFocusedAttribute] === kCFBooleanTrue, info[kAXEnabledAttribute] === kCFBooleanTrue,
      let count = info[kAXNumberOfCharactersAttribute], CFGetTypeID(count) == CFNumberGetTypeID(),
      let length = count as? Int, length >= selection.location, length != NSNotFound,
      field.range(from: info[kAXSelectedTextRangeAttribute]) == selection
    else { return false }
    if let owner = info[kAXWindowAttribute], !CFEqual(owner, window) { return false }
    if let raw = info[kAXSubroleAttribute] {
      guard let subrole = raw as? String, subrole != kAXSecureTextFieldSubrole else { return false }
    }
    if let value = info[Self.protected], value !== kCFBooleanFalse { return false }
    if let raw = info[kAXSelectedTextRangesAttribute] {
      guard let ranges = raw as? [CFTypeRef], ranges.count == 1,
        field.range(from: ranges[0]) == selection
      else { return false }
    }
    let editable = [info["AXEditable"], info[kAXIsEditableAttribute]].compactMap { $0 }
    return editable.isEmpty ? writable(field) : editable.allSatisfy { $0 === kCFBooleanTrue }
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
