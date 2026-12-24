import AppKit
import HyprIPC
import TerminalWindow

@MainActor struct TerminalAlerts {
  let window: NSWindow
  let view: TerminalView
  let settings: WindowSettings

  static func cannotLaunchTool(_ settings: WindowSettings) {
    let alert = NSAlert()
    alert.messageText = settings.text("Cannot start tool")
    alert.informativeText =
      settings.configError
      ?? settings.text("Check the program and working directory in your HyprTerm configuration.")
    NSApp.activate()
    alert.runModal()
  }

  /// Remote callers request one decision. Only the person at this window can approve it.
  func request(_ command: TerminalCommand) -> Bool {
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

  func showConfigError(_ problem: String) {
    let alert = NSAlert()
    alert.messageText = settings.text("Your HyprTerm configuration was not loaded")
    alert.informativeText =
      problem + "\n\n"
      + settings.text("Default settings apply. Correct the file and open a new window.")
    alert.beginSheetModal(for: window)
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

extension TerminalAlerts {
  func confirmClose(
    choices: [SessionClose.Choice], failed: Bool, respond: @escaping (SessionClose.Choice) -> Void
  ) {
    let alert = NSAlert()
    let canHide = !failed && choices.contains(.background)
    if failed {
      alert.messageText = window.title
      alert.informativeText = settings.text(
        "Input and output have stopped. Keeping the window open preserves the last screen. Ending the session may stop programs and discard unsaved work."
      )
    } else if canHide {
      alert.messageText = settings.text("Keep this session running?")
      alert.informativeText = settings.text(
        "You can return to this terminal from Sessions. Ending the session may stop programs and discard unsaved work."
      )
    } else {
      alert.messageText = settings.text("End this temporary session?")
      alert.informativeText = settings.text(
        "Closing disconnects the shell and may stop running programs. Unsaved work may be lost. You cannot resume this session."
      )
    }

    let actions = canHide ? choices : choices.filter { $0 != .background }
    for action in actions {
      switch action {
      case .background: alert.addButton(withTitle: settings.text("Keep Running in Background"))
      case .cancel:
        let title = canHide ? settings.text("Cancel") : settings.text("Keep Open")
        alert.addButton(withTitle: title).keyEquivalent = "\u{1b}"
      case .end:
        alert.addButton(withTitle: settings.text("End Session")).hasDestructiveAction = true
      }
    }
    alert.beginSheetModal(for: window) { response in
      let index = response.rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
      respond(actions.indices.contains(index) ? actions[index] : .cancel)
    }
  }
}
