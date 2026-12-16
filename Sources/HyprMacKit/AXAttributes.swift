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

extension AXUIElement {
  func writable(_ name: String) -> Bool {
    var flag = DarwinBoolean(false)
    return AXUIElementIsAttributeSettable(self, name as CFString, &flag) == .success
      && flag.boolValue
  }

  /// Keep the private lookup local. Missing IDs are never inferred from titles.
  var number: CGWindowID? {
    typealias Lookup = @convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError
    guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "_AXUIElementGetWindow")
    else { return nil }
    var number: CGWindowID = 0
    guard unsafeBitCast(symbol, to: Lookup.self)(self, &number) == .success, number != 0 else {
      return nil
    }
    return number
  }
}

extension CGRect {
  func matches(_ other: CGRect) -> Bool {
    abs(minX - other.minX) <= 1 && abs(minY - other.minY) <= 1 && abs(width - other.width) <= 1
      && abs(height - other.height) <= 1
  }

  func topLeftCoordinates(top: CGFloat) -> CGRect {
    CGRect(x: minX, y: top - maxY, width: width, height: height)
  }

  var coordinates: [Double] { [minX, minY, width, height] }
}
