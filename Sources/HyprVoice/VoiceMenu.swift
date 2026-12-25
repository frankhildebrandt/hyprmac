import AppKit
import HyprConfig
import HyprIPC

@MainActor final class VoiceMenu: NSObject {
  private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  private let send: (VoiceCommand) -> Void

  init(send: @escaping (VoiceCommand) -> Void) {
    self.send = send
    super.init()
    item.button?.toolTip = "HyprVoice"
  }

  func update(_ state: VoiceState, setup: VoiceSetup) {
    let phase = state.dictation.phase
    let icon =
      switch phase {
      case .idle:
        setup.faultyPage != nil
          ? "exclamationmark.triangle" : state.awaited != nil ? "waveform.badge.mic" : "waveform"
      case .listening: "mic.fill"
      case .transcribing: "waveform.circle"
      }
    let detail = state.menuDescription(setup.text)
    item.button?.image = NSImage(systemSymbolName: icon, accessibilityDescription: detail)
    item.button?.toolTip = detail
    item.button?.contentTintColor = phase == .listening ? .systemOrange : nil
    let text = setup.text
    let menu = NSMenu()
    func add(_ action: VoiceCommand) {
      let entry = menu.addItem(
        withTitle: action.title(text), action: #selector(selected), keyEquivalent: "")
      entry.target = self
      entry.representedObject = action.rawValue
    }
    if setup.faultyPage != nil {
      menu.addItem(
        withTitle: setup.configNotice ?? text("Invalid configuration"), action: nil,
        keyEquivalent: "")
    }
    if phase == .listening { add(.stop) }
    if state.canChangeMode { add(.mode) }
    if phase == .idle {
      if state.pending == nil { add(.start) } else { add(.copy) }
    }
    if state.visible { add(.cancel) }
    if phase == .idle {
      menu.addItem(.separator())
      add(.settings)
      add(.dictionary)
      add(.reload)
      if state.pending == nil {
        AppUpdates.shared.addItems(to: menu, text: text.callAsFunction)
        menu.addItem(.separator())
        add(.quit)
      }
    }
    item.menu = menu
  }

  @objc private func selected(_ item: NSMenuItem) {
    guard let name = item.representedObject as? String, let action = VoiceCommand(rawValue: name)
    else { return }
    DispatchQueue.main.async { [weak self] in self?.send(action) }
  }
}
