import SwiftUI

/// The macOS field editor keeps composition, selection and editing separate from picker commands.
public struct PickerField: NSViewRepresentable {
  public enum Command {
    case move(Int)
    case cancel, submit
  }
  private let input: String
  private let placeholder: String
  private let label: String
  private let change: (String) -> Void
  private let perform: (Command) -> Bool

  public init(
    input: String, placeholder: String, label: String,
    change: @escaping (String) -> Void, perform: @escaping (Command) -> Bool
  ) {
    self.input = input
    self.placeholder = placeholder
    self.label = label
    self.change = change
    self.perform = perform
  }

  public func makeCoordinator() -> Coordinator { Coordinator(self) }

  public func makeNSView(context: Context) -> NSTextField {
    let field = NSTextField(string: input)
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

  public func updateNSView(_ field: NSTextField, context: Context) {
    context.coordinator.parent = self
    field.placeholderString = placeholder
    field.setAccessibilityLabel(label)
    if field.stringValue != input { field.stringValue = input }
  }

  @MainActor public final class Coordinator: NSObject, NSTextFieldDelegate {
    fileprivate var parent: PickerField

    fileprivate init(_ parent: PickerField) { self.parent = parent }

    public func controlTextDidChange(_ notification: Notification) {
      if let field = notification.object as? NSTextField { parent.change(field.stringValue) }
    }

    public func control(
      _ control: NSControl, textView: NSTextView, doCommandBy command: Selector
    ) -> Bool {
      guard !textView.hasMarkedText() else { return false }
      switch command {
      case #selector(NSResponder.moveDown(_:)): return parent.perform(.move(1))
      case #selector(NSResponder.moveUp(_:)): return parent.perform(.move(-1))
      case #selector(NSResponder.cancelOperation(_:)): return parent.perform(.cancel)
      case #selector(NSResponder.insertNewline(_:)): return parent.perform(.submit)
      default: return false
      }
    }
  }
}
