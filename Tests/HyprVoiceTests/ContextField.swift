import ApplicationServices
import Foundation
import HyprDictation
import Testing

@MainActor final class ContextField {
  var pid: pid_t = 128410
  var bundle = "example.editor"
  var secure = false
  var trusted = true
  var attributes: [String: CFTypeRef] = [
    kAXRoleAttribute: kAXTextAreaRole as CFString, kAXFocusedAttribute: kCFBooleanTrue,
    kAXEnabledAttribute: kCFBooleanTrue, "AXEditable": kCFBooleanTrue,
    kAXNumberOfCharactersAttribute: NSNumber(value: 1234),
  ]
  var writable = false
  var elapsed: Duration = .zero
  var onTarget: () -> Void = {}
  var onMetadata: () -> Void = {}
  var onRead: () -> Void = {}
  var window: AXUIElement? = AXUIElementCreateApplication(128412)
  var field: AXUIElement? = AXUIElementCreateApplication(128411)
  var selection: NSRange? = NSRange(location: 5, length: 0)
  var result: CFTypeRef? = "Hi 👋" as CFString
  var queries: [NSRange] = []

  func serve(_ access: DictationAccess, in directory: URL) throws -> DictationService {
    access.current = target
    access.trusted = { self.trusted }
    access.insert = { _, words in words == "Done" }
    return try DictationService(directory: directory, access: access, verify: { _ in true })
  }

  func target() -> Target {
    onTarget()
    let focus = Focus(pid: pid, window: window, field: field, selection: selection, secure: secure)
    let target = Target(
      name: "Editor", bundle: bundle, focus: focus, anchor: nil, windowBounds: .zero)
    target.reader.current = self.target
    target.reader.now = { .now + self.elapsed }
    target.reader.trusted = { self.trusted }
    target.reader.writable = { _ in self.writable }
    target.reader.attributes = { [self] element, keys in
      #expect(element == field)
      #expect(!keys.contains(kAXValueAttribute) && !keys.contains(kAXSelectedTextAttribute))
      onMetadata()
      var snapshot = attributes
      if let selection, snapshot[kAXSelectedTextRangeAttribute] == nil {
        var range = CFRange(location: selection.location, length: selection.length)
        snapshot[kAXSelectedTextRangeAttribute] = AXValueCreate(.cfRange, &range)
      }
      return keys.map { snapshot[$0] ?? kCFNull }
    }
    target.reader.parameterized = { [self] element, key, value in
      #expect(element == field)
      #expect(key == kAXStringForRangeParameterizedAttribute)
      var range = CFRange()
      guard AXValueGetValue(value, .cfRange, &range) else { return nil }
      queries.append(NSRange(location: range.location, length: range.length))
      onRead()
      return result
    }
    return target
  }
}
