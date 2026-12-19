import AppKit
import TerminalWindow

@MainActor struct TerminalAlerts {
  let window: NSWindow
  let view: TerminalView
  let settings: WindowSettings

  /// Remote callers request one decision. Only the person at this window can approve it.
  func request(_ command: TerminalControl.Command) -> Bool {
    guard NSApp.isActive, window.isKeyWindow, window.firstResponder === view,
      window.attachedSheet == nil
    else { return false }
    let alert = NSAlert()
    alert.addButton(withTitle: settings.text("Cancel"))
    switch command {
    case .copy:
      alert.messageText = settings.text("Allow copying the selection?")
      alert.informativeText = settings.text(
        "An external command wants to replace your clipboard with the selected terminal text.")
      alert.addButton(withTitle: settings.text("Copy"))
    case .paste:
      alert.messageText = settings.text("Allow pasting into this terminal?")
      alert.informativeText = settings.text(
        "An external command wants to send your clipboard text to the running program.")
      alert.addButton(withTitle: settings.text("Paste"))
    }
    alert.beginSheetModal(for: window) { [weak view] response in
      guard response == .alertSecondButtonReturn, let view, NSApp.isActive else { return }
      switch command {
      case .copy: view.copy(nil)
      case .paste: view.paste(nil)
      }
    }
    return true
  }

  func showPasteWarning(_ warning: TerminalEditor.Warning) {
    guard window.attachedSheet == nil else { return }
    let alert = NSAlert()
    switch warning {
    case .confirm(let text):
      alert.messageText = settings.text("Paste multiple lines?")
      alert.informativeText = settings.text("Line breaks may run commands immediately.")
      alert.addButton(withTitle: settings.text("Cancel"))
      alert.addButton(withTitle: settings.text("Paste"))
      alert.beginSheetModal(for: window) { [weak view] response in
        if response == .alertSecondButtonReturn { view?.editor?.confirmPaste(text) }
      }
    case .tooLarge:
      alert.messageText = settings.text("Paste too large")
      alert.informativeText = settings.text(
        "No text was pasted. Try a smaller selection or wait for the program to catch up.")
      alert.beginSheetModal(for: window)
    }
  }
}
