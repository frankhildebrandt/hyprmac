import AppKit
import HyprConfig
import HyprDictation
import HyprIPC

extension VoiceHost {
  func performCommand(_ args: [String]) { binding(args, pressed: true) }

  func binding(_ args: [String], pressed: Bool) {
    guard let name = args.first, let command = hold.command(for: name, pressed: pressed) else {
      return
    }
    perform(command, held: name == "voice.hold")
  }

  func perform(_ command: VoiceCommand, held: Bool = false) {
    do {
      if held {
        try runtime.hold(command)
      } else {
        try runtime.execute(command)
      }
    } catch let failure as VoiceFailure {
      runtime.state.confirmation = nil
      runtime.state.failure = failure
      present()
    } catch {
      present()
    }
  }

  func refresh() {
    guard runtime.state.dictation.phase == .idle else {
      deferredReload = true
      return
    }
    try? reload()
    present()
  }

  func updateMonitor() {
    if !setup.hasAccess && runtime.state.dictation.phase != .idle { perform(.cancel) }
    connectIfNeeded()
    monitor?.stop()
    monitor = nil
    if setup.observeOption {
      monitor = OptionMonitor(modes: setup.settings.modeKey) { [weak self] in
        self?.perform($0, held: true)
      }
    }
  }

  func reload() throws {
    setup.refresh()
    try setup.loadConfiguration(setup.config, register: keys.replace)
    hold = HoldKey()
    updateMonitor()
  }
}
