import AppKit
import HyprWindowing

extension NSEvent {
  /// Let a text field follow its usual shortcuts. The answer tells whether somebody took the action.
  @MainActor func edit(from sender: Any) -> Bool {
    editingAction.map { NSApp.sendAction($0, to: nil, from: sender) } ?? false
  }
}
