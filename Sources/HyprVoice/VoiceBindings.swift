import AppKit
import HyprConfig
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

  func reload() throws {
    setup.refresh()
    do {
      let next = try VoiceSettings.read(VoiceSetup.config)
      try keys.replace(next.carbon)
      monitor?.stop()
      monitor = nil
      hold = HoldKey()
      runtime.settings = next
      setup.settings = next
      setup.invalid = false
      if next.rightOption {
        monitor = OptionMonitor { [weak self] in self?.perform($0, held: true) }
      }
    } catch {
      setup.invalid = true
      throw CommandError("Check Lua configuration, LuaJIT and shortcut conflicts")
    }
  }
}
