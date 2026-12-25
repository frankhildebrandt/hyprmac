import AppKit
import Carbon
import HyprIPC

package struct RightOption {
  package enum Event { case down, threshold, chord, up, shiftDown, shiftUp }
  private enum State { case idle, pending, recording, interrupted }
  private var state = State.idle
  private let modes: Bool

  /// With `modes`, a tap on Shift changes the mode of a recording instead of cancelling it.
  package init(modes: Bool = false) { self.modes = modes }

  package mutating func receive(_ event: Event) -> VoiceCommand? {
    switch event {
    case .down:
      if state == .idle { state = .pending }
    case .threshold:
      guard state == .pending else { return nil }
      state = .recording
      return .start
    case .chord:
      guard state != .idle else { return nil }
      defer { state = .interrupted }
      if state == .recording { return .cancel }
    case .shiftDown where modes && state == .recording: return .mode
    case .shiftUp where modes && state == .recording: return nil
    case .shiftDown, .shiftUp: return receive(.chord)
    case .up:
      defer { state = .idle }
      if state == .recording { return .stop }
    }
    return nil
  }
}

/// Observe modifier edges without suppressing keyboard events or inspecting typed characters.
@MainActor package final class OptionMonitor {
  private var monitor: Any?
  private var delay: Task<Void, Never>?
  private let modes: Bool
  private var key: RightOption
  private let action: (VoiceCommand) -> Void

  package init(modes: Bool, action: @escaping (VoiceCommand) -> Void) {
    self.modes = modes
    key = RightOption(modes: modes)
    self.action = action
    monitor = NSEvent.addGlobalMonitorForEvents(matching: [.flagsChanged, .keyDown]) {
      [weak self] event in
      MainActor.assumeIsolated { self?.observe(event) }
    }
  }

  package func reset() {
    delay?.cancel()
    delay = nil
    key = RightOption(modes: modes)
  }

  package func stop() {
    reset()
    if let monitor { NSEvent.removeMonitor(monitor) }
    monitor = nil
  }

  private func observe(_ event: NSEvent) {
    if event.type == .flagsChanged, [kVK_Shift, kVK_RightShift].contains(Int(event.keyCode)) {
      handle(event.modifierFlags.contains(.shift) ? .shiftDown : .shiftUp)
      return
    }
    guard event.type == .flagsChanged, event.keyCode == kVK_RightOption else {
      handle(.chord)
      return
    }
    let flags = event.modifierFlags
    if flags.rawValue & UInt(NX_DEVICERALTKEYMASK) == 0 {
      handle(.up)
      return
    }
    guard flags.intersection([.command, .control, .shift]).isEmpty,
      flags.rawValue & UInt(NX_DEVICELALTKEYMASK) == 0
    else { return }
    handle(.down)
    delay = Task { [weak self] in
      do { try await Task.sleep(for: .milliseconds(160)) } catch { return }
      self?.handle(.threshold)
    }
  }

  private func handle(_ event: RightOption.Event) {
    delay?.cancel()
    delay = nil
    if let command = key.receive(event) { action(command) }
  }
}
