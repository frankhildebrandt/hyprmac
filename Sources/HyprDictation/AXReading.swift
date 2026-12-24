import ApplicationServices

/// The Accessibility readers that dictation and window management share.
extension AXUIElement {
  package func attribute(_ name: String) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(self, name as CFString, &value) == .success else {
      return nil
    }
    return value
  }

  package func writable(_ name: String) -> Bool {
    var flag = DarwinBoolean(false)
    return AXUIElementIsAttributeSettable(self, name as CFString, &flag) == .success
      && flag.boolValue
  }

  package var axFrame: CGRect? {
    var origin = CGPoint.zero
    var size = CGSize.zero
    guard read(attribute(kAXPositionAttribute), .cgPoint, &origin),
      read(attribute(kAXSizeAttribute), .cgSize, &size)
    else { return nil }
    return CGRect(origin: origin, size: size)
  }

  func read<T>(_ raw: CFTypeRef?, _ type: AXValueType, _ result: inout T) -> Bool {
    guard let raw, CFGetTypeID(raw) == AXValueGetTypeID() else { return false }
    return withUnsafeMutablePointer(to: &result) { AXValueGetValue(raw as! AXValue, type, $0) }
  }
}
