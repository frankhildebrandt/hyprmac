import ApplicationServices
import Foundation
import HyprDictation
import Observation
import Testing

/// A Teams window can precede its embedded editor in the Accessibility tree.
@MainActor @Observable final class TeamsFixture {
  let pid: pid_t = 128410
  var enhanced = false
  var webEnhanced = false
  var readableWeb = true
  var followsHostOnReset = false
  var ready = false
  var ignoreFirstRestore = false
  var changes: [Bool] = []
  var webChanges: [Bool] = []

  func target() -> Target {
    let window = AXUIElementCreateApplication(pid + 1)
    let field = ready ? AXUIElementCreateApplication(pid + 2) : nil
    let focus = Focus(
      pid: pid, window: window, field: field,
      selection: field == nil ? nil : .init(location: 0, length: 0),
      secure: false)
    return Target(name: "Teams", bundle: "com.microsoft.teams2", focus: focus, anchor: nil)
  }

  func simulate(_ access: TeamsFocus) {
    access.isEditor = { _ in true }
    access.controls = { id in
      #expect(id == self.pid)
      return [
        .init(
          read: { self.enhanced },
          write: { value in
            self.changes.append(value)
            if !value && self.ignoreFirstRestore {
              self.ignoreFirstRestore = false
              return .cannotComplete
            }
            self.enhanced = value
            if value {
              self.webEnhanced = true
              self.ready = true
            } else if self.followsHostOnReset {
              self.webEnhanced = false
            }
            return .notImplemented
          }),
        .init(
          read: { self.readableWeb ? self.webEnhanced : nil },
          write: { value in
            self.webChanges.append(value)
            self.webEnhanced = value
            return .notImplemented
          }),
      ]
    }
  }
}
