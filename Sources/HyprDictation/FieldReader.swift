import AppKit

/// Copies of one captured target share a single attempt. Never retain the result.
@MainActor package final class FieldReader {
  package nonisolated static let utf16Limit = 500
  static let messageTimeout: Float = 0.1
  package var now: () -> ContinuousClock.Instant = { .now }
  private var requested = false
  package var trusted: () -> Bool = { AXIsProcessTrusted() }
  package var current: () -> Target? = { Target.current(forContext: true) }
  package var writable: (AXUIElement) -> Bool = { $0.writable(kAXSelectedTextAttribute) }
  package var attributes: (AXUIElement, [String]) -> [CFTypeRef]? = { field, keys in
    var values: CFArray?
    guard AXUIElementCopyMultipleAttributeValues(field, keys as CFArray, [], &values) == .success
    else { return nil }
    return values as? [CFTypeRef]
  }

  package var parameterized: (AXUIElement, String, AXValue) -> CFTypeRef? = { field, key, value in
    var result: CFTypeRef?
    guard
      AXUIElementCopyParameterizedAttributeValue(field, key as CFString, value, &result)
        == .success
    else { return nil }
    return result
  }

  func read(_ target: Target, current: () -> Target?, while authorized: () -> Bool) -> String? {
    guard !requested else { return nil }
    requested = true
    let focus = target.focus
    guard focus.pid > 0, !target.bundle.isEmpty, let field = focus.field, let window = focus.window,
      let selection = focus.selection, selection.length == 0,
      selection.location > 0, selection.location != NSNotFound
    else { return nil }
    // Keep this optional read well inside the private channel's four-second timeout.
    let deadline = now() + .milliseconds(500)
    guard AXUIElementSetMessagingTimeout(field, Self.messageTimeout) == .success else { return nil }
    defer { AXUIElementSetMessagingTimeout(field, 0) }

    func valid() -> Bool { !Task.isCancelled && now() < deadline && authorized() }
    func allowed() -> Bool {
      guard valid(), let live = current(), live.bundle == target.bundle,
        focus.matches(live.focus), valid(), editable(field, in: window, selection: selection)
      else { return false }
      return valid()
    }

    let length = min(selection.location, Self.utf16Limit)
    var range = CFRange(location: selection.location - length, length: length)
    guard allowed(), let value = AXValueCreate(.cfRange, &range),
      let raw = parameterized(field, kAXStringForRangeParameterizedAttribute, value) as? NSString,
      raw.length == length, allowed()
    else { return nil }
    return Self.validated(raw as String)
  }

  static func validated(_ text: String) -> String? {
    guard text.utf16.count <= utf16Limit, !text.allSatisfy(\.isWhitespace),
      !text.unicodeScalars.contains(where: {
        ($0.properties.generalCategory == .control && $0 != "\n")
          || $0.properties.isBidiControl || $0 == "\u{FFFD}"
      })
    else { return nil }
    return text
  }
}

extension Target {
  /// Call once after dictation starts, never while capturing or confirming the target.
  package func precedingText() -> String? {
    reader.read(self, current: reader.current, while: reader.trusted)
  }
}
