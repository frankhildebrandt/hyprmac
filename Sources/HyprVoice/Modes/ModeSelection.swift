import HyprDictation
import HyprIPC

extension VoiceRuntime {
  /// Capture the models when recording starts. A later sign-in cannot take over a dictation.
  func offerModes(of profile: VoiceProfile, for app: Target) -> [VoiceMode.ID: Rewriter] {
    var rewriters: [VoiceMode.ID: Rewriter] = [:]
    if app.identified {
      for mode in profile.modes { rewriters[mode.id] = rewriter(mode, profile) }
    }
    state.modes = profile.modes.filter { rewriters[$0.id] != nil }
    state.mode = state.modes.first { $0 == profile.startMode }
    return rewriters
  }

  /// Every mode follows in turn. After the last one comes the text as spoken.
  func nextMode() throws {
    guard state.canChangeMode else {
      throw CommandError("No mode available")
    }
    let next = state.modes.firstIndex { $0 == state.mode }.map { $0 + 1 } ?? 0
    state.mode = next < state.modes.endIndex ? state.modes[next] : nil
  }
}

extension VoiceSetup {
  func rewriter(_ mode: VoiceMode, _ profile: VoiceProfile) -> VoiceRuntime.Rewriter? {
    switch mode.engine {
    case .apple: LocalEditor.rewriter(for: mode, spoken: profile.locale)
    case .translate:
      mode.locale.flatMap { translator.rewriter(from: profile.locale, to: $0) }
    case .chatgpt:
      chat.rewriter(mode.instructions(spoken: profile.locale), model: overrides.chatModel)
    }
  }
}

extension VoiceHost {
  /// Languages can be installed at any time, so every change of the settings asks macOS again.
  func prepareTranslations(_ settings: VoiceSettings) {
    translating?.cancel()
    translating = Task { [translator = setup.translator] in await translator.refresh(settings) }
  }
}
