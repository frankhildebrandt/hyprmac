import HyprConfig
import SwiftUI

/// The macOS field editor handles selection, input methods and standard editing commands.
struct LocationField: NSViewRepresentable {
  let scene: BrowserScene
  let entry: LocationEntry
  let text: AppText

  func makeCoordinator() -> Coordinator { Coordinator(scene: scene, id: entry.id) }

  func makeNSView(context: Context) -> NSTextField {
    let field = NSTextField(string: entry.input)
    field.delegate = context.coordinator
    field.isEditable = true
    field.isBordered = false
    field.drawsBackground = false
    field.focusRingType = .none
    field.font = .systemFont(ofSize: 17)
    field.usesSingleLineMode = true
    field.lineBreakMode = .byTruncatingTail
    field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    DispatchQueue.main.async { [weak field] in
      guard let field, field.window != nil else { return }
      field.selectText(nil)
    }
    return field
  }

  func updateNSView(_ field: NSTextField, context: Context) {
    field.placeholderString = text("Enter an address or search")
    field.setAccessibilityLabel(text("Address or Search"))
    if field.stringValue != entry.input { field.stringValue = entry.input }
  }

  @MainActor final class Coordinator: NSObject, NSTextFieldDelegate {
    private let scene: BrowserScene
    private let id: UUID

    init(scene: BrowserScene, id: UUID) {
      self.scene = scene
      self.id = id
    }

    func controlTextDidChange(_ notification: Notification) {
      guard scene.location?.id == id, let field = notification.object as? NSTextField else {
        return
      }
      scene.location?.input = field.stringValue
    }

    func control(
      _ control: NSControl, textView: NSTextView, doCommandBy command: Selector
    ) -> Bool {
      guard scene.location?.id == id, !textView.hasMarkedText() else { return false }
      switch command {
      case #selector(NSResponder.moveDown(_:)): scene.moveLocation(by: 1)
      case #selector(NSResponder.moveUp(_:)): scene.moveLocation(by: -1)
      case #selector(NSResponder.cancelOperation(_:)): scene.showLocation(nil)
      case #selector(NSResponder.insertNewline(_:)): scene.submitLocation()
      default: return false
      }
      return true
    }
  }
}
