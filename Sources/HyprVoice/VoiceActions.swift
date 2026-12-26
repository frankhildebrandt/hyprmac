import Foundation
import HyprDictation
import HyprIPC

extension VoiceRuntime {
  @discardableResult
  package func execute(_ command: VoiceCommand, remote: Bool = false, held: Bool = false) throws
    -> Message
  {
    if command == .stop && opening != nil && !remote {
      finishAttempt()
      return ["phase": state.dictation.phase.rawValue]
    }
    if remote && [.stop, .copy, .mode].contains(command) {
      return try request(command)
    }
    switch command {
    case .start:
      pause = nil
      return try start(remote: remote, held: held)
    case .stop:
      try release()
    case .mode: try nextMode()
    case .copy:
      guard let words = state.pending, copy(words) else { throw CommandError("No copy available") }
      state.pending = nil
    case .cancel:
      if state.confirmation != .copy { state.pending = nil }
      clear()
      state.failure = nil
    case .status:
      return [
        "phase": state.dictation.phase.rawValue, "pendingCopy": state.pending != nil,
        "confirmationRequired": state.confirmation != nil || hasProposal(),
      ]
    case .reload, .settings, .dictionary, .chatgpt, .quit:
      guard state.dictation.phase == .idle, command != .quit || state.pending == nil else {
        throw CommandError("Finish the current dictation first")
      }
      if opening != nil || state.confirmation == .start {
        finishAttempt()
        state.confirmation = nil
      }
      try application(command)
    }
    state.confirmation = nil
    changed()
    return ["phase": state.dictation.phase.rawValue]
  }

  private func start(remote: Bool, held: Bool) throws -> Message {
    guard opening == nil, state.dictation.phase == .idle, state.pending == nil,
      state.confirmation == nil || (!remote && state.confirmation == .start)
    else { throw CommandError("Finish or dismiss the current dictation first") }
    if state.confirmation == nil {
      state.target = nil
      state.profile = nil
      if diagnostics != nil { attempt = VoiceAttempt(linked: link != nil) }
    }
    if let link { return open(link, remote: remote, held: held) }
    do {
      guard trusted() else { throw VoiceFailure.accessibility }
      guard let app = target() else { throw VoiceFailure.noTarget }
      guard !app.focus.secure else { throw VoiceFailure.protectedField }
      if state.confirmation == .start {
        guard state.target?.hasFocus(app) == true,
          state.profile == settings.profile(for: app.bundle)
        else { throw VoiceFailure.noTarget }
      } else if TeamsFocus.needed(for: app) {
        attempt?.field.observe(app)
        return prepare(remote: remote, held: held) { [weak self] in
          guard let self else { return nil }
          return await teams.recover(app) { trusted() && link == nil ? target() : nil }
        }
      }
      return try accept(app, remote: remote, held: held)
    } catch {
      state.confirmation = nil
      finishAttempt(.failed, failure: error as? VoiceFailure)
      throw error
    }
  }

  func accept(_ field: Target, remote: Bool, held: Bool) throws -> Message {
    let field = attempt?.field.track(field) ?? field
    if remote { return try request(.start, captured: field) }
    try begin(field)
    if held { owner = state.dictation.id }
    state.confirmation = nil
    changed()
    return ["phase": state.dictation.phase.rawValue]
  }

  private func request(_ command: VoiceCommand, captured: Target? = nil) throws -> Message {
    switch command {
    case .start where state.dictation.phase == .idle && state.pending == nil:
      guard let app = captured, !app.focus.secure else {
        throw CommandError("No available target")
      }
      state.target = app
      state.profile = settings.profile(for: app.bundle)
      state.failure = nil
    case .stop where state.dictation.phase == .listening: break
    case .copy where state.pending != nil: break
    case .mode where state.canChangeMode: break
    default: throw CommandError("Action unavailable")
    }
    state.confirmation = command
    changed()
    return ["confirmationRequired": true]
  }
}

extension VoiceRuntime {
  package func listen(session: UUID?) throws -> LocalServer {
    try LocalServer(directory: Endpoint.voice.directory(session: session)) { [weak self] line in
      Wire.reply(line, commands: VoiceCommand.actions, app: .voice) { args in
        try DispatchQueue.main.sync {
          guard let self else { throw CommandError("HyprVoice is stopping") }
          if let update = try UpdateCommand(args, domain: "voice") {
            if update == .check && (self.state.visible || self.opening != nil) {
              throw CommandError("Finish the current dictation first")
            }
            return try AppUpdates.shared.perform(update)
          }
          if let action = VoiceCommand(rawValue: args[0]) {
            return try self.execute(action, remote: true)
          }
          guard !self.state.visible, self.opening == nil else {
            throw CommandError("Finish or dismiss the current dictation first")
          }
          guard let propose = self.propose else { throw CommandError("Settings unavailable") }
          try propose(args)
          return ["confirmationRequired": true]
        }
      }
    }
  }
}
