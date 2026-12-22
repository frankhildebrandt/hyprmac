import AppKit

/// Copies of one captured target share a single attempt. Never retain the result.
@MainActor package final class FieldReader {
  private static let limit = 500
  private var requested = false
  package var trusted: () -> Bool = { AXIsProcessTrusted() }
  package var current: () -> Target? = { Target.current() }
  package var writable: (AXUIElement) -> Bool = { $0.writableSelection }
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
    func allowed() -> Bool {
      guard !Task.isCancelled, authorized(), let now = current(), now.bundle == target.bundle,
        focus.matches(now.focus), editable(field, in: window, selection: selection)
      else { return false }
      return !Task.isCancelled && authorized()
    }

    let length = min(selection.location, Self.limit)
    var range = CFRange(location: selection.location - length, length: length)
    guard allowed(), let value = AXValueCreate(.cfRange, &range),
      let raw = parameterized(field, kAXStringForRangeParameterizedAttribute, value) as? NSString,
      raw.length == length, allowed()
    else { return nil }
    return Self.validated(raw as String)
  }

  static func validated(_ text: String) -> String? {
    guard text.utf16.count <= limit, !text.allSatisfy(\.isWhitespace),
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
