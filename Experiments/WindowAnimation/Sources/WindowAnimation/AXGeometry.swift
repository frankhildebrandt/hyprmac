import AppKit

extension AXUIElement {
  func attribute(_ name: String) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(self, name as CFString, &value) == .success else {
      return nil
    }
    return value
  }

  private func geometry(_ name: String) -> AXValue? {
    guard let value = attribute(name), CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
    return (value as! AXValue)
  }

  var axFrame: CGRect? {
    var origin = CGPoint.zero
    var size = CGSize.zero
    guard let position = geometry(kAXPositionAttribute),
      let dimensions = geometry(kAXSizeAttribute),
      AXValueGetValue(position, .cgPoint, &origin), AXValueGetValue(dimensions, .cgSize, &size)
    else { return nil }
    return CGRect(origin: origin, size: size)
  }

  func setPosition(_ origin: CGPoint) -> AXError {
    var point = origin
    guard let value = AXValueCreate(.cgPoint, &point) else { return .illegalArgument }
    return AXUIElementSetAttributeValue(self, kAXPositionAttribute as CFString, value)
  }

  func setSize(_ size: CGSize) -> AXError {
    var dimensions = size
    guard let value = AXValueCreate(.cgSize, &dimensions) else { return .illegalArgument }
    return AXUIElementSetAttributeValue(self, kAXSizeAttribute as CFString, value)
  }
}
