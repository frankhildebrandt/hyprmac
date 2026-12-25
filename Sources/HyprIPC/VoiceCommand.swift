/// Outside clients can request actions, but they never receive audio or words.
package enum VoiceCommand: String, CaseIterable, Sendable {
  case status = "voice.status"
  case start = "voice.start"
  case stop = "voice.stop"
  case cancel = "voice.cancel"
  case reload = "voice.reload"
  case settings = "voice.settings"
  case dictionary = "voice.dictionary"
  case chatgpt = "voice.chatgpt"
  case mode = "voice.mode"
  case copy = "voice.copy"
  case quit = "voice.quit"

  package static let actions =
    allCases.map { Action($0.rawValue, [], $0.summary) } + [
      Action(
        "voice.preference", ["setting", "value"],
        "Request a temporary model, locale, punctuation, rewrite, mode (off, proofread, english or a mode from Lua), activation (on, off), language, playback (off, lower, pause) or playback_volume (0–1) setting. Requires local confirmation."
      ),
      Action(
        "voice.word.set", ["target", "spelling", "variants", "sharing"],
        "Request a saved spelling for * or a bundle ID. Pass variants as a JSON array string and sharing as local or cloud. Requires local confirmation and separate sharing consent.",
        choices: ["sharing": VoiceWordCommand.Sharing.allCases.map(\.rawValue)]),
      Action(
        "voice.word.favorite", ["target", "spelling", "favorite"],
        "Request favorite status (on or off) for a personal spelling. Requires local confirmation.",
        choices: ["favorite": ["on", "off"]]),
      Action(
        "voice.word.remove", ["target", "spelling"],
        "Request removal of a personal spelling for * or a bundle ID. Requires local confirmation."),
      Action(
        "voice.context", ["bundle", "mode"],
        "Request a persistent field context rule for one app bundle ID (off, local, cloud, lua). Requires local confirmation. Never returns field text.",
        choices: ["mode": contextModes]),
      Action(
        "voice.download", ["model"],
        "Request apple, apple-dictation, whisper-tiny, whisper-base, whisper-small or parakeet. Requires local confirmation."
      ),
      Action(
        "voice.reset_usage", [],
        "Request clearing local Groq word counts for all apps. Requires local confirmation. Returns no usage data."
      ),
      Action(
        "voice.reset", [],
        "Request a return to the current Lua settings. Requires local confirmation."),
      Action(
        "voice.cancel_download", [],
        "Request cancellation of a Whisper or Parakeet download. Requires local confirmation."),
    ] + UpdateCommand.actions("voice")

  package static let contextModes = ["off", "local", "cloud", "lua"]

  private var summary: String {
    switch self {
    case .status: "Read HyprVoice state without audio, text or target details"
    case .start: "Request dictation in the focused field. Requires local confirmation."
    case .stop: "Request a final transcription and insertion. Requires local confirmation."
    case .cancel: "Discard the current dictation"
    case .reload: "Reload the personal HyprVoice Lua configuration"
    case .settings: "Open HyprVoice settings on this Mac"
    case .dictionary: "Open the HyprVoice dictionary locally. Returns no entries."
    case .chatgpt: "Open the ChatGPT settings in HyprVoice. Sign-in requires local interaction."
    case .mode:
      "Switch the current dictation to the next text mode. Requires local confirmation."
    case .copy: "Ask to copy the pending dictation locally. Returns no text."
    case .quit: "Quit HyprVoice when idle"
    }
  }
}
