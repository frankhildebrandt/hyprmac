import AppKit
import Carbon

/// Only capture identity and geometry. No field value or surrounding text is requested.
@MainActor package struct Target {
  package let name: String
  package let bundle: String
  package let focus: Focus
  package let anchor: CGRect?
  package let ticket: UUID?

  package init(name: String, bundle: String, focus: Focus, anchor: CGRect?, ticket: UUID? = nil) {
    self.name = name
    self.bundle = bundle
    self.focus = focus
    self.anchor = anchor
    self.ticket = ticket
  }

  package var identified: Bool {
    !focus.secure && (ticket != nil || (focus.field != nil && focus.window != nil))
  }

  package static func current() -> Target? {
    guard let app = NSWorkspace.shared.frontmostApplication, app != .current else { return nil }
    let pid = app.processIdentifier
    let element = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(element, 0.25)
    let electron =
      app.bundleURL.map {
        FileManager.default.fileExists(
          atPath: $0.appending(path: "Contents/Frameworks/Electron Framework.framework").path)
      } ?? false
    let focus = read(
      pid: pid, application: element, secure: IsSecureEventInputEnabled(), electron: electron,
      enable: { element.enableElectronAccessibility() },
      element: {
        $0.element($1)
      })
    let rect = focus.field?.caret ?? focus.field?.bounds ?? focus.window?.bounds
    return Target(
      name: app.localizedName ?? "", bundle: app.bundleIdentifier ?? "", focus: focus,
      anchor: rect)
  }

  package static func read(
    pid: pid_t, application: AXUIElement, secure: Bool, electron: Bool = false,
    enable: () -> Void = {},
    element: (AXUIElement, String) -> AXUIElement?
  ) -> Focus {
    if electron && !secure { enable() }
    let field = element(application, kAXFocusedUIElementAttribute)
    let window =
      element(application, kAXFocusedWindowAttribute)
      ?? field.flatMap { element($0, kAXWindowAttribute) }
    let protected =
      secure || field?.value(kAXSubroleAttribute) as? String == kAXSecureTextFieldSubrole
    return Focus(pid: pid, window: window, field: field, selection: field?.range, secure: protected)
  }

  /// Never retry an ambiguous AX write. Revalidate the target immediately before each delivery.
  package func insert(_ text: String) async -> Bool {
    guard let field = focus.field, !focus.secure else { return false }
    let method = Insertion.method(
      role: field.value(kAXRoleAttribute) as? String ?? "",
      editable: field.value("AXEditable") as? Bool, writableSelection: field.writableSelection,
      webEditor: field.inWebArea,
      insertionPoint: field.value(kAXInsertionPointLineNumberAttribute) as? Int != nil)
    guard focus.matches(Self.current()?.focus), !Task.isCancelled else { return false }
    return await method.deliver {
      AXUIElementSetAttributeValue(field, kAXSelectedTextAttribute as CFString, text as CFString)
    } paste: {
      guard focus.matches(Self.current()?.focus), !Task.isCancelled else { return false }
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
    }
  }
}

extension AXUIElement {
  fileprivate func enableElectronAccessibility() {
    let key = "AXManualAccessibility"
    if value(key) as? Bool != true {
      AXUIElementSetAttributeValue(self, key as CFString, kCFBooleanTrue)
    }
  }

  /// Web editors need their normal paste event to update the document model.
  fileprivate var inWebArea: Bool {
    var node: AXUIElement? = self
    for _ in 0..<12 {
      guard let item = node else { break }
      if item.value(kAXRoleAttribute) as? String == "AXWebArea" { return true }
      node = item.element(kAXParentAttribute)
    }
    return false
  }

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
