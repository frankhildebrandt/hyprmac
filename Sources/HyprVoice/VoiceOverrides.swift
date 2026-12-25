import Foundation
import HyprConfig

package enum VoiceChoice: String, Sendable, CaseIterable {
  case apple
  case appleDictation = "apple-dictation"
  case whisperTiny = "whisper-tiny"
  case whisperBase = "whisper-base"
  case whisperSmall = "whisper-small"
  case parakeet
  case openai
  case openaiLive = "openai-live"
  case groqWhisper = "groq-whisper-large-v3"
  case groqTurbo = "groq-whisper-large-v3-turbo"

  var engine: VoiceModel {
    switch self {
    case .apple: .apple
    case .appleDictation: .appleDictation
    case .whisperTiny, .whisperBase, .whisperSmall: .whisper
    case .parakeet: .parakeet
    case .openai: .openai
    case .openaiLive: .openaiLive
    case .groqWhisper: .groqWhisper
    case .groqTurbo: .groqTurbo
    }
  }

  var title: String {
    switch self {
    case .apple: "Apple"
    case .appleDictation: "Apple Dictation"
    case .whisperTiny: "Whisper Tiny"
    case .whisperBase: "Whisper Base"
    case .whisperSmall: "Whisper Small"
    case .parakeet: "Parakeet TDT 0.6B v3"
    case .openai: "OpenAI API"
    case .openaiLive: "GPT-Live-Transcribe"
    case .groqWhisper: "Groq · Whisper Large V3"
    case .groqTurbo: "Groq · Whisper Large V3 Turbo"
    }
  }
}

/// Keep user choices independent of Lua. Reloading replaces only the underlying settings.
package struct VoiceOverrides: Sendable, Equatable {
  package var model: VoiceChoice?
  package var locale: String?
  package var punctuation: VoiceProfile.Punctuation?
  package var language: AppLanguage?
  package var rewrite: Bool?
  package var mode: String?
  package var activation: Bool?
  package var playback: PlaybackMode?
  package var playbackVolume: Double?
  package var chatModel: String?
  package var active: Bool { self != Self() }

  func apply(to profile: inout VoiceProfile) {
    if let model { profile.model = model.engine }
    if let locale { profile.locale = locale }
    if let punctuation { profile.punctuation = punctuation }
    if let rewrite { profile.rewrite = rewrite }
    if let mode { profile.mode = mode }
    if let playback { profile.playback = playback }
    if let playbackVolume { profile.playbackVolume = playbackVolume }
  }
}
