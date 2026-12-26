import HyprDictation
import HyprIPC

extension VoiceRuntime {
  package func attach(_ desktop: VoiceLink, disconnected: @escaping () -> Void) {
    link = desktop
    desktop.ended = { [weak self, weak desktop] in
      guard let self, let desktop, self.link === desktop else { return }
      self.link = nil
      self.attempt?.field.disconnected()
      if self.opening != nil || self.state.confirmation == .start
        || self.state.dictation.phase == .listening
      {
        self.clear(.failed, failure: .accessibility)
        self.state.failure = .accessibility
      }
      disconnected()
      self.changed()
    }
  }

  func finishAttempt(_ outcome: VoiceReport.Outcome = .cancelled, failure: VoiceFailure? = nil) {
    if let attempt {
      diagnostics?.record(attempt.report(outcome, failure: failure))
      self.attempt = nil
    }
    opening?.cancel()
    opening = nil
    heldDuringOpen = false
    teams.finish()
    link?.discard()
  }

  func open(_ desktop: VoiceLink, remote: Bool, held: Bool) -> Message {
    prepare(remote: remote, held: held) { [weak self] in
      guard let self else { return nil }
      if state.confirmation == .start {
        guard let original = state.target, let ticket = original.ticket,
          await desktop.matches(ticket, diagnostics: original.diagnostics), desktop === link,
          state.profile == settings.profile(for: original.bundle)
        else { return nil }
        return original
      }
      let field = await desktop.capture(diagnostics: attempt?.field)
      return desktop === link ? field : nil
    }
  }

  /// A key release or sleep can cancel capture while an editor is becoming accessible.
  func prepare(remote: Bool, held: Bool, resolve: @escaping @MainActor () async -> Target?)
    -> Message
  {
    let confirming = state.confirmation == .start
    heldDuringOpen = held
    opening = Task { [weak self] in
      guard let self, !Task.isCancelled else { return }
      let field = await resolve()
      guard !Task.isCancelled else { return }
      guard let field, !confirming || state.confirmation == .start else {
        return failedOpen(.noTarget)
      }
      opening = nil
      heldDuringOpen = false
      do {
        _ = try accept(field, remote: remote, held: held)
      } catch {
        failedOpen(error as? VoiceFailure ?? .noTarget)
      }
    }
    return remote ? ["confirmationRequired": true] : ["phase": "preparing"]
  }

  private func failedOpen(_ failure: VoiceFailure) {
    finishAttempt(.failed, failure: failure)
    state.confirmation = nil
    state.failure = failure
    changed()
  }
}
