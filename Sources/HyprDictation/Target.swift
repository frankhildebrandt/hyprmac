import AppKit
import Carbon

/// Capture only identity and geometry. Reading preceding text requires a separate request.
@MainActor package struct Target {
  package let reader = FieldReader()
  package internal(set) var diagnostics: FieldDiagnostics?
  package let name: String
  package let bundle: String
  package let focus: Focus
  package let anchor: CGRect?
  private let capturedBounds: CGRect?
  package let ticket: UUID?
  private let electron: Bool

  package init(
    name: String, bundle: String, focus: Focus, anchor: CGRect?, ticket: UUID? = nil,
    electron: Bool = false, windowBounds: CGRect? = nil
  ) {
    self.name = name
    self.bundle = bundle
    self.focus = focus
    self.anchor = anchor
    self.capturedBounds = windowBounds
    self.ticket = ticket
    self.electron = electron
  }

  /// Read geometry only for presentation, never for the repeated focus checks.
  package var windowBounds: CGRect? { capturedBounds ?? focus.window?.bounds }

  package var identified: Bool {
    !focus.secure && (ticket != nil || (focus.field != nil && focus.window != nil))
  }

  /// Optional context checks need identity only, without geometry or Electron setup.
  package static func current(forContext: Bool = false) -> Target? {
    guard let app = NSWorkspace.shared.frontmostApplication, app != .current else { return nil }
    let pid = app.processIdentifier
    let element = AXUIElementCreateApplication(pid)
    let timeout: Float = forContext ? FieldReader.messageTimeout : 0.25
    guard AXUIElementSetMessagingTimeout(element, timeout) == .success else { return nil }
    let electron =
      !forContext
      && (app.bundleURL.map {
        FileManager.default.fileExists(
          atPath: $0.appending(path: "Contents/Frameworks/Electron Framework.framework").path)
      } ?? false)
    let focus = read(
      pid: pid, application: element, secure: IsSecureEventInputEnabled(), electron: electron,
      enable: { element.enableElectronAccessibility() },
      element: {
        guard let item = $0.element($1) else { return nil }
        if forContext, AXUIElementSetMessagingTimeout(item, timeout) != .success { return nil }
        return item
      })
    let rect =
      forContext ? nil : (focus.field?.caret ?? focus.field?.bounds ?? focus.window?.bounds)
    return Target(
      name: app.localizedName ?? "", bundle: app.bundleIdentifier ?? "", focus: focus,
      anchor: rect, electron: electron)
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
      secure || field?.attribute(kAXSubroleAttribute) as? String == kAXSecureTextFieldSubrole
    return Focus(pid: pid, window: window, field: field, selection: field?.range, secure: protected)
  }

  private func focusedField() -> Focus? {
    guard NSWorkspace.shared.frontmostApplication?.processIdentifier == focus.pid else {
      return nil
    }
    let app = AXUIElementCreateApplication(focus.pid)
    AXUIElementSetMessagingTimeout(app, 0.25)
    return Self.read(pid: focus.pid, application: app, secure: IsSecureEventInputEnabled()) {
      $0.element($1)
    }
  }

  /// Web editors need their normal paste event to update the document model.
  package func isWebEditor(
    role: (AXUIElement) -> String?, parent: (AXUIElement) -> AXUIElement?
  ) -> Bool {
    if electron { return true }
    var node = focus.field
    let deadline = ContinuousClock.now + .milliseconds(200)
    for _ in 0..<64 {
      guard let item = node, ContinuousClock.now < deadline else { break }
      switch role(item) {
      case "AXWebArea": return true
      case kAXWindowRole, kAXApplicationRole: return false
      default: node = parent(item)
      }
    }
    return false
  }

  /// Never retry an ambiguous AX write. Revalidate the target immediately before each delivery.
  package func insert(_ text: String) async -> Bool {
    guard let field = focus.field, !focus.secure else { return false }
    let web = isWebEditor(
      role: { $0.attribute(kAXRoleAttribute) as? String },
      parent: { $0.element(kAXParentAttribute) })
    let method = insertion(
      role: field.attribute(kAXRoleAttribute) as? String ?? "",
      editable: field.attribute("AXEditable") as? Bool,
      writableSelection: field.writable(kAXSelectedTextAttribute),
      webEditor: web,
      insertionPoint: field.attribute(kAXInsertionPointLineNumberAttribute) as? Int != nil)
    guard method != .manual else { return false }
    let check = focus.check(focusedField())
    guard check == .matched || isReachable, !Task.isCancelled else {
      diagnostics?.report.focus = check
      diagnostics?.report.issue = .focusChanged
      return false
    }
    let text = spaced(text)
    return await method.deliver(diagnostics: diagnostics) {
      AXUIElementSetAttributeValue(field, kAXSelectedTextAttribute as CFString, text as CFString)
    } paste: {
      await FocusLoan(original: focus, current: focusedField).paste(diagnostics: diagnostics) {
        await paste(text, web: web)
      }
    }
  }

  private func paste(_ text: String, web: Bool) async -> Bool {
    if web {
      return await Paste.intoEditor(
        text, on: .general, original: focus, current: focusedField, diagnostics: diagnostics,
        press: Paste.menuAction(in: focus.pid), shortcut: sendShortcut)
    }
    guard focus.verify(focusedField(), diagnostics: diagnostics), !Task.isCancelled else {
      return false
    }
    return await Paste.deliver(text, on: .general, diagnostics: diagnostics) {
      guard focus.verify(focusedField(), diagnostics: diagnostics), !Task.isCancelled else {
        return false
      }
      return Paste.shortcut(sendShortcut, diagnostics: diagnostics)
    }
  }

  private func sendShortcut() -> Bool {
    guard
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
