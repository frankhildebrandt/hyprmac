import HyprConfig
import HyprIPC

extension VoiceModel {
  package func apiNotice(_ text: AppText) -> String? {
    switch self {
    case .openai: text("Selecting OpenAI API sends recordings to OpenAI and uses API billing.")
    case .openaiLive:
      text("Audio streams to OpenAI as you speak. API charges can apply even if you cancel.")
    default: nil
    }
  }

  func name(_ text: AppText) -> String {
    switch self {
    case .apple: "Apple"
    case .whisper: "Whisper"
    case .parakeet: "Parakeet"
    case .openai: "OpenAI"
    case .openaiLive: VoiceChoice.openaiLive.title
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
    case .copy: text("Copy")
    case .settings: text("Settings")
    case .chatgpt: "ChatGPT"
    case .reload: text("Reload configuration")
    case .quit: text("Quit HyprVoice")
    case .status: "HyprVoice"
    }
  }
}

extension VoiceFailure {
  func message(_ text: AppText) -> String {
    switch self {
    case .accessibility:
      text("Allow Accessibility in Settings so HyprVoice can check the text field.")
    case .protectedField: text("Dictation is unavailable in protected fields.")
    case .noTarget: text("Select a text field in another app and try again.")
    case .microphone: text("Allow microphone access and check your input device.")
    case .tooLong: text("Recording stopped after five minutes. Start a shorter dictation.")
    case .silence: text("No speech detected. Try again.")
    case .speechUnavailable: text("Prepare Apple speech recognition for this language in Settings.")
    case .invalidAudio: text("Audio input changed. Check the microphone and try again.")
    case .missingModel: text("Download the model in Settings or check the paths in Lua.")
    case .recognizer: text("The local recognizer could not transcribe this audio.")
    case .key: text("Check your OpenAI key in Settings.")
    case .service: text("OpenAI could not transcribe this audio.")
    case .timeout: text("Transcription took too long. Try a shorter dictation.")
    }
  }
}

extension VoiceState {
  func heading(_ text: AppText) -> String {
    if confirmation != nil { return text("Confirmation required") }
    if failure != nil { return "HyprVoice" }
    if pending != nil { return text("Ready to copy") }
    return dictation.phase == .listening ? text("Listening") : text("Transcribing")
  }

  package func caption(_ text: AppText) -> String {
    if let confirmation {
      switch confirmation {
      case .start where profile?.model == .openaiLive:
        return text("Stream audio to OpenAI for this client? API charges apply.")
      case .start: return text("A client wants to start dictation here. Allow recording?")
      case .stop: return text("A client wants to finish dictation and insert the text.")
      case .copy: return text("A client wants to copy the dictation to your clipboard.")
      default: break
      }
    }
    if let failure { return failure.message(text) }
    if !words.isEmpty { return words }
    if dictation.phase == .transcribing { return text("Finishing your dictation…") }
    if missingPreview { return text("The transcript will appear when you finish.") }
    return text("Speak now…")
  }
}
