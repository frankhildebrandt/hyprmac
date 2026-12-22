import HyprDictation
import HyprIPC

extension VoiceRuntime {
  package func attach(_ desktop: VoiceLink, disconnected: @escaping () -> Void) {
    link = desktop
    desktop.ended = { [weak self, weak desktop] in
      guard let self, let desktop, self.link === desktop else { return }
      self.link = nil
      if self.opening != nil || self.state.confirmation == .start
        || self.state.dictation.phase == .listening
      {
        self.clear()
        self.state.failure = .accessibility
      }
      disconnected()
      self.changed()
    }
  }

  func abortOpen() {
    opening?.cancel()
    opening = nil
    heldDuringOpen = false
  }

  /// Keep key-up and sleep effective even while HyprMac is resolving a busy editor.
  func open(_ desktop: VoiceLink, remote: Bool, held: Bool) throws -> Message {
    guard opening == nil, state.dictation.phase == .idle, state.pending == nil,
      state.confirmation == nil || (!remote && state.confirmation == .start)
    else { throw CommandError("Finish or dismiss the current dictation first") }
    let confirming = state.confirmation == .start
    heldDuringOpen = held
    opening = Task { [weak self] in
      guard let self, !Task.isCancelled else { return }
      let field: Target?
      if confirming {
        guard let original = state.target, let ticket = original.ticket else {
          return failedOpen(.noTarget)
        }
        let same = await desktop.matches(ticket)
        field = same && state.profile == settings.profile(for: original.bundle) ? original : nil
      } else {
        field = await desktop.capture()
      }
      guard !Task.isCancelled else { return }
      guard desktop === link, let field, !confirming || state.confirmation == .start else {
        return failedOpen(.noTarget)
      }
      opening = nil
      heldDuringOpen = false
      do {
        if remote {
          _ = try request(.start, captured: field)
        } else {
          try begin(field)
          if held { owner = state.dictation.id }
          state.confirmation = nil
          changed()
        }
      } catch {
        failedOpen(error as? VoiceFailure ?? .noTarget)
      }
    }
    return remote ? ["confirmationRequired": true] : ["phase": "preparing"]
  }

  private func failedOpen(_ failure: VoiceFailure) {
    abortOpen()
    state.confirmation = nil
    state.failure = failure
    link?.discard()
    changed()
  }
}
