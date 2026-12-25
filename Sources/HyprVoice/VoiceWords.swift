import HyprConfig
import HyprIPC

extension VoiceChoice {
  func name(_ text: AppText) -> String {
    self == .appleDictation ? engine.name(text) : title
  }
}

extension VoiceModel {
  package func apiNotice(_ text: AppText) -> String? {
    switch self {
    case .openai: text("Selecting OpenAI API sends recordings to OpenAI and uses API billing.")
    case .openaiLive:
      text("Audio streams to OpenAI as you speak. API charges can apply even if you cancel.")
    case .groqWhisper, .groqTurbo:
      text("Groq receives the recording on release. Usage limits and API charges may apply.")
    default: nil
    }
  }

  func name(_ text: AppText) -> String {
    switch self {
    case .apple: "Apple"
    case .appleDictation: text("Apple Dictation")
    case .whisper: "Whisper"
    case .parakeet: "Parakeet"
    case .openai: "OpenAI"
    case .openaiLive: VoiceChoice.openaiLive.title
    case .groqWhisper: VoiceChoice.groqWhisper.title
    case .groqTurbo: VoiceChoice.groqTurbo.title
    case .external: text("Local tool")
    }
  }
}

extension VoiceCommand {
  func title(_ text: AppText) -> String {
    switch self {
    case .start: text("Start dictation")
    case .stop: text("Insert")
    case .cancel: text("Cancel")
    case .mode: text("Next mode")
    case .copy: text("Copy")
    case .settings: text("Settings")
    case .dictionary: text("Dictionary")
    case .chatgpt: "ChatGPT"
    case .reload: text("Reload configuration")
    case .quit: text("Quit HyprVoice")
    case .status: "HyprVoice"
    }
  }
}

extension VoiceFailure {
  func message(_ text: AppText, provider: VoiceKey? = nil) -> String {
    switch self {
    case .accessibility:
      text("Allow Accessibility in Settings so HyprVoice can check the text field.")
    case .protectedField: text("Dictation is unavailable in protected fields.")
    case .noTarget: text("Select a text field in another app and try again.")
    case .microphone: text("Allow microphone access and check your input device.")
    case .tooLong: text("Recording stopped after five minutes. Start a shorter dictation.")
    case .speechUnavailable: text("Prepare Apple speech recognition for this language in Settings.")
    case .invalidAudio: text("The recording was incomplete. Please try again.")
    case .missingModel: text("Download the model in Settings or check the paths in Lua.")
    case .recognizer: text("The local recognizer could not transcribe this audio.")
    case .key where provider == .groq: text("Check your Groq key in Settings.")
    case .key: text("Check your OpenAI key in Settings.")
    case .groqLimit: text("Groq usage limit reached. Try again later.")
    case .service where provider == .groq: text("Groq could not transcribe this audio.")
    case .service: text("OpenAI could not transcribe this audio.")
    case .timeout: text("Transcription took too long. Try a shorter dictation.")
    }
  }
}

extension VoiceState {
  func modelDescription(_ text: AppText) -> String? {
    guard let profile else { return nil }
    let name = profile.model == .openaiLive ? "OpenAI Live" : profile.model.name(text)
    return name + (usingChatGPT ? " + ChatGPT" : "") + " · " + profile.languageCode.uppercased()
  }

  package func menuDescription(_ text: AppText) -> String {
    guard dictation.phase != .idle else {
      return awaited.map { "HyprVoice · " + text("Waiting for “%@”", $0.text) } ?? "HyprVoice"
    }
    return [heading(text), target?.name, modelDescription(text)]
      .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
  }

  func heading(_ text: AppText) -> String {
    if confirmation != nil { return text("Confirmation required") }
    if failure != nil { return "HyprVoice" }
    if pending != nil { return text("Ready to copy") }
    return dictation.phase == .listening ? text("Listening") : text("Transcribing")
  }

  package func caption(_ text: AppText) -> String {
    if let confirmation {
      if let profile, profile.context == .cloud, let provider = profile.model.audioProvider {
        let recipient = provider == .groq ? "Groq" : "OpenAI"
        switch confirmation {
        case .start where profile.model == .openaiLive:
          return text(
            "Stream audio and up to 500 characters before the cursor to OpenAI? API charges apply.")
        case .start:
          return text(
            "Start dictation? On release, %@ receives audio and up to 500 characters before the cursor.",
            recipient)
        case .stop where profile.model != .openaiLive:
          return text(
            "Send audio and up to 500 characters before the cursor to %@ and insert the result?",
            recipient)
        default: break
        }
      }
      switch confirmation {
      case .start where profile?.model == .openaiLive:
        return text("Stream audio to OpenAI for this request? API charges apply.")
      case .start where profile?.model.audioProvider == .groq:
        return text("Start dictation for this request? Groq receives the audio on release.")
      case .stop where profile?.model.audioProvider == .groq:
        return text("Send the recording to Groq and insert the text for this request?")
      case .start:
        return text("An external command wants to start dictation here. Allow recording?")
      case .stop: return text("An external command wants to finish dictation and insert the text.")
      case .mode:
        return text("An external command wants to switch the mode of this dictation.")
      case .copy: return text("An external command wants to copy the dictation to your clipboard.")
      default: break
      }
    }
    if let failure { return failure.message(text, provider: profile?.model.audioProvider) }
    if !words.isEmpty { return words }
    if dictation.phase == .transcribing { return text("Finishing your dictation…") }
    if missingPreview { return text("The transcript will appear when you finish.") }
    return text("Speak now…")
  }
}
