import AppKit
import Carbon

/// Only capture identity and geometry. No field value or surrounding text is requested.
@MainActor package struct Target {
  let name: String
  let bundle: String
  let focus: Focus
  let anchor: CGRect?

  package init(name: String, bundle: String, focus: Focus, anchor: CGRect?) {
    self.name = name
    self.bundle = bundle
    self.focus = focus
    self.anchor = anchor
  }

  static func current() -> Target? {
    guard let app = NSWorkspace.shared.frontmostApplication, app != .current else { return nil }
    let pid = app.processIdentifier
    let element = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(element, 0.25)
    let window = element.element(kAXFocusedWindowAttribute)
    let field = element.element(kAXFocusedUIElementAttribute)
    let secure =
      IsSecureEventInputEnabled()
      || field?.value(kAXSubroleAttribute) as? String == kAXSecureTextFieldSubrole
    let selection = field?.range
    let focus = Focus(pid: pid, window: window, field: field, selection: selection, secure: secure)
    let rect = field?.caret ?? field?.bounds ?? window?.bounds
    return Target(
      name: app.localizedName ?? "", bundle: app.bundleIdentifier ?? "", focus: focus,
      anchor: rect)
  }

  /// A failed AX write can be ambiguous. Never retry by pasting after attempting one.
  func insert(_ text: String) async -> Bool {
    guard let field = focus.field, !focus.secure else { return false }
    let method = Insertion.method(
      role: field.value(kAXRoleAttribute) as? String ?? "",
      editable: field.value("AXEditable") as? Bool, writableSelection: field.writableSelection)
    guard focus.matches(Self.current()?.focus), !Task.isCancelled else { return false }
    switch method {
    case .direct:
      return AXUIElementSetAttributeValue(
        field, kAXSelectedTextAttribute as CFString, text as CFString) == .success
    case .paste:
      return await Paste.deliver(text, on: .general) {
        guard focus.matches(Self.current()?.focus), !Task.isCancelled,
          let source = CGEventSource(stateID: .privateState),
          let down = CGEvent(
            keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true),
          let up = CGEvent(
            keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false)
        else { return false }
        for event in [down, up] {
          event.flags = .maskCommand
          event.postToPid(focus.pid)
        }
        return true
      }
    case .manual: return false
    }
  }
}

extension AXUIElement {
  fileprivate func value(_ key: String) -> CFTypeRef? {
    var result: CFTypeRef?
    guard AXUIElementCopyAttributeValue(self, key as CFString, &result) == .success else {
      return nil
    }
    return result
  }

  fileprivate func element(_ key: String) -> AXUIElement? {
    guard let item = value(key), CFGetTypeID(item) == AXUIElementGetTypeID() else { return nil }
    return (item as! AXUIElement)
  }

  fileprivate var writableSelection: Bool {
    var settable = DarwinBoolean(false)
    return AXUIElementIsAttributeSettable(self, kAXSelectedTextAttribute as CFString, &settable)
      == .success && settable.boolValue
  }

  fileprivate func read<T>(_ raw: CFTypeRef?, _ type: AXValueType, _ result: inout T) -> Bool {
    guard let raw, CFGetTypeID(raw) == AXValueGetTypeID() else { return false }
    return withUnsafeMutablePointer(to: &result) { AXValueGetValue(raw as! AXValue, type, $0) }
  }

  fileprivate var range: NSRange? {
    var selected = CFRange()
    guard read(value(kAXSelectedTextRangeAttribute), .cfRange, &selected) else { return nil }
    return NSRange(location: selected.location, length: selected.length)
  }

  fileprivate var caret: CGRect? {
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

  fileprivate var bounds: CGRect? {
    var origin = CGPoint.zero
    var size = CGSize.zero
    guard read(value(kAXPositionAttribute), .cgPoint, &origin),
      read(value(kAXSizeAttribute), .cgSize, &size), size.height > 0
    else { return nil }
    return CGRect(origin: origin, size: size)
  }
}
