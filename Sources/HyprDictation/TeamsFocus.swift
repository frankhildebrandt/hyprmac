import AppKit

@MainActor package final class TeamsFocus {
  @MainActor package struct Control {
    let read: () -> Bool?
    let write: (Bool) -> AXError

    package init(read: @escaping () -> Bool?, write: @escaping (Bool) -> AXError) {
      self.read = read
      self.write = write
    }
  }

  package var controls: @MainActor (pid_t) -> [Control] = Control.teams
  package var isEditor: (AXUIElement) -> Bool = { field in
    guard let role = field.attribute(kAXRoleAttribute) as? String,
      [kAXTextAreaRole, kAXTextFieldRole, kAXComboBoxRole].contains(role)
    else { return false }
    return field.attribute(kAXFocusedAttribute) as? Bool == true
      && field.attribute(kAXEnabledAttribute) as? Bool != false
      && field.attribute("AXEditable") as? Bool != false
  }
  private var restore: [(Control, Bool)] = []
  private(set) var request: UUID?
  package var lifetime = DictationAccess.ticketLifetime
  private var expiry: Task<Void, Never>?
  package init() {}

  package static func needed(for target: Target) -> Bool {
    target.bundle == "com.microsoft.teams2" && !target.focus.secure
      && target.focus.window != nil && target.focus.field == nil
  }

  /// Teams can apply AXEnhancedUserInterface despite returning kAXErrorNotImplemented.
  /// Changing its host can also enable the embedded WebView in a second process.
  package func recover(_ original: Target, current: () -> Target?) async -> Target? {
    guard Self.needed(for: original) else { return nil }
    let switches = controls(original.focus.pid)
    let states = switches.compactMap { $0.read() }
    guard states.count == switches.count, let host = switches.first, let enabled = states.first
    else { return nil }
    let id = UUID()
    request = id
    if !enabled {
      restore = Array(zip(switches, states))
      _ = host.write(true)
    }
    for delay in [0, 25, 50, 100, 200, 300] {
      if delay > 0 { try? await Task.sleep(for: .milliseconds(delay)) }
      guard request == id else { return nil }
      guard !Task.isCancelled, let field = current(), field.bundle == original.bundle,
        field.focus.pid == original.focus.pid, field.focus.window == original.focus.window,
        !field.focus.secure
      else { break }
      if let element = field.focus.field, let caret = field.focus.selection,
        caret.location >= 0, caret.location != NSNotFound, caret.length >= 0, isEditor(element)
      {
        expiry = Task { [weak self, lifetime] in
          do { try await Task.sleep(for: lifetime) } catch { return }
          if self?.request == id { self?.finish() }
        }
        return field
      }
    }
    finish()
    return nil
  }

  package func finish() {
    expiry?.cancel()
    expiry = nil
    request = nil
    for (control, previous) in restore where control.read() != previous {
      _ = control.write(previous)
      if control.read() != previous { _ = control.write(previous) }
    }
    restore.removeAll()
  }
}

extension TeamsFocus.Control {
  fileprivate static func teams(_ pid: pid_t) -> [Self] {
    guard let app = NSRunningApplication(processIdentifier: pid),
      app.bundleIdentifier == "com.microsoft.teams2", let bundle = app.bundleURL
    else { return [] }
    let web = bundle.appending(
      path: "Contents/Helpers/Microsoft Teams WebView.app/Contents/MacOS/Microsoft Teams WebView")
    let helpers = NSRunningApplication.runningApplications(
      withBundleIdentifier: "com.microsoft.teams2.helper"
    )
    .filter { $0.executableURL?.path == web.path }
    return ([app] + helpers).map { process in
      let ax = AXUIElementCreateApplication(process.processIdentifier)
      AXUIElementSetMessagingTimeout(ax, 0.15)
      let key = "AXEnhancedUserInterface"
      return Self(
        read: { process.isTerminated ? nil : ax.attribute(key) as? Bool },
        write: { value in
          guard !process.isTerminated else { return .invalidUIElement }
          return AXUIElementSetAttributeValue(
            ax, key as CFString, value ? kCFBooleanTrue : kCFBooleanFalse)
        })
    }
  }
}
