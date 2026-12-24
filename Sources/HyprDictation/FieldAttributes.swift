import AppKit

extension AXUIElement {
  func enableElectronAccessibility() {
    let key = "AXManualAccessibility"
    if attribute(key) as? Bool != true {
      AXUIElementSetAttributeValue(self, key as CFString, kCFBooleanTrue)
    }
  }

  func element(_ key: String) -> AXUIElement? {
    guard let item = attribute(key), CFGetTypeID(item) == AXUIElementGetTypeID() else { return nil }
    return (item as! AXUIElement)
  }

  var range: NSRange? {
    range(from: attribute(kAXSelectedTextRangeAttribute))
  }

  func range(from raw: CFTypeRef?) -> NSRange? {
    var selected = CFRange()
    guard read(raw, .cfRange, &selected) else { return nil }
    return NSRange(location: selected.location, length: selected.length)
  }

  var caret: CGRect? {
    guard let selection = attribute(kAXSelectedTextRangeAttribute) else { return nil }
    var raw: CFTypeRef?
    var result = CGRect.zero
    guard
      AXUIElementCopyParameterizedAttributeValue(
        self, kAXBoundsForRangeParameterizedAttribute as CFString, selection, &raw) == .success,
      read(raw, .cgRect, &result), result.height > 0
    else { return nil }
    return result
  }

  /// An element without height cannot anchor the overlay.
  var bounds: CGRect? { axFrame.flatMap { $0.size.height > 0 ? $0 : nil } }
}
