import AppKit

extension AXUIElement {
  func enableElectronAccessibility() {
    let key = "AXManualAccessibility"
    if value(key) as? Bool != true {
      AXUIElementSetAttributeValue(self, key as CFString, kCFBooleanTrue)
    }
  }

  func value(_ key: String) -> CFTypeRef? {
    var result: CFTypeRef?
    guard AXUIElementCopyAttributeValue(self, key as CFString, &result) == .success else {
      return nil
    }
    return result
  }

  func element(_ key: String) -> AXUIElement? {
    guard let item = value(key), CFGetTypeID(item) == AXUIElementGetTypeID() else { return nil }
    return (item as! AXUIElement)
  }

  var writableSelection: Bool {
    var settable = DarwinBoolean(false)
    return AXUIElementIsAttributeSettable(self, kAXSelectedTextAttribute as CFString, &settable)
      == .success && settable.boolValue
  }

  private func read<T>(_ raw: CFTypeRef?, _ type: AXValueType, _ result: inout T) -> Bool {
    guard let raw, CFGetTypeID(raw) == AXValueGetTypeID() else { return false }
    return withUnsafeMutablePointer(to: &result) { AXValueGetValue(raw as! AXValue, type, $0) }
  }

  var range: NSRange? {
    range(from: value(kAXSelectedTextRangeAttribute))
  }

  func range(from raw: CFTypeRef?) -> NSRange? {
    var selected = CFRange()
    guard read(raw, .cfRange, &selected) else { return nil }
    return NSRange(location: selected.location, length: selected.length)
  }

  var caret: CGRect? {
    guard let selection = value(kAXSelectedTextRangeAttribute) else { return nil }
    var raw: CFTypeRef?
    var result = CGRect.zero
    guard
      AXUIElementCopyParameterizedAttributeValue(
        self, kAXBoundsForRangeParameterizedAttribute as CFString, selection, &raw) == .success,
      read(raw, .cgRect, &result), result.height > 0
    else { return nil }
    return result
  }

  var bounds: CGRect? {
    var origin = CGPoint.zero
    var size = CGSize.zero
    guard read(value(kAXPositionAttribute), .cgPoint, &origin),
      read(value(kAXSizeAttribute), .cgSize, &size), size.height > 0
    else { return nil }
    return CGRect(origin: origin, size: size)
  }
}
