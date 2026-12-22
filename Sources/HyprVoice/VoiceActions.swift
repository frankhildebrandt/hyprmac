import Foundation
import HyprDictation
import HyprIPC

extension VoiceRuntime {
  @discardableResult
  package func execute(_ command: VoiceCommand, remote: Bool = false, held: Bool = false) throws
    -> Message
  {
    if command == .start, let link {
      return try open(link, remote: remote, held: held)
    }
    if command == .stop && opening != nil && !remote {
      abortOpen()
      return ["phase": state.dictation.phase.rawValue]
    }
    if command == .start, !trusted() { throw VoiceFailure.accessibility }
    if remote && [.start, .stop, .copy].contains(command) {
      return try request(command)
    }
    switch command {
    case .start:
      guard state.dictation.phase == .idle, state.pending == nil else {
        throw CommandError("Finish or dismiss the current dictation first")
      }
      guard let app = target() else { throw VoiceFailure.noTarget }
      guard !app.focus.secure else { throw VoiceFailure.protectedField }
      if state.confirmation == .start {
        guard state.target?.focus.matches(app.focus) == true,
          state.target?.bundle == app.bundle, state.profile == settings.profile(for: app.bundle)
        else { throw VoiceFailure.noTarget }
      }
      try begin(app)
    case .stop:
      try release()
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
    case .reload, .settings, .chatgpt, .quit:
      guard state.dictation.phase == .idle, command != .quit || state.pending == nil else {
        throw CommandError("Finish the current dictation first")
      }
      try application(command)
    }
    state.confirmation = nil
    changed()
    return ["phase": state.dictation.phase.rawValue]
  }

  func request(_ command: VoiceCommand, captured: Target? = nil) throws -> Message {
    switch command {
    case .start where state.dictation.phase == .idle && state.pending == nil:
      guard let app = captured ?? target(), !app.focus.secure else {
        throw CommandError("No available target")
      }
      state.target = app
      state.profile = settings.profile(for: app.bundle)
      state.failure = nil
    case .stop where state.dictation.phase == .listening: break
    case .copy where state.pending != nil: break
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
      DispatchQueue.main.sync {
        Wire.reply(line, commands: VoiceCommand.actions) { args in
          guard let self else { throw CommandError("HyprVoice is stopping") }
          if let action = VoiceCommand(rawValue: args[0]) {
            return try self.execute(action, remote: true)
          }
          guard let propose = self.propose, !self.state.visible, self.opening == nil else {
            throw CommandError("Settings unavailable")
          }
          try propose(args)
          return ["confirmationRequired": true]
        }
      }
    }
  }
}
