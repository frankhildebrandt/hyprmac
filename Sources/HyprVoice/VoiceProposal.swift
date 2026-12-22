import Foundation
import HyprConfig
import HyprIPC

package enum VoiceProposal: Identifiable {
  case reset
  case cancelDownload(VoiceChoice)
  case download(VoiceChoice, String)
  case setting(String, String)
  case word(VoiceWordCommand, original: VoiceWord?, id: UUID = UUID())

  package var id: String {
    switch self {
    case .reset: "voice.reset"
    case .cancelDownload(let model): "voice.cancel_download " + model.rawValue
    case .download(let model, let locale): model.title + (model == .apple ? " · " + locale : "")
    case .setting(let key, let value): key + " = " + value
    case .word(_, _, let id): id.uuidString
    }
  }

  func canAccept(shareWord: Bool) -> Bool {
    guard case .word(let request, let original, _) = self else { return true }
    return request.remove ? original != nil : !request.word.cloud || shareWord
  }
}

extension VoiceSetup {
  package func offer(_ args: [String]) throws {
    guard proposal == nil else { throw CommandError("A request is awaiting confirmation") }
    if args == ["voice.reset"] {
      proposal = .reset
    } else if args == ["voice.cancel_download"], let downloading {
      proposal = .cancelDownload(downloading)
    } else if args.count == 2, args[0] == "voice.download",
      let model = VoiceChoice(rawValue: args[1]), model == .apple || model.pack != nil
    {
      proposal = .download(model, effective.profile(for: "").locale)
    } else if args.count == 3, args[0] == "voice.preference" {
      var trial = overrides
      try trial.set(args[1], args[2])
      proposal = .setting(args[1], args[2])
    } else if args.first?.hasPrefix("voice.word.") == true {
      let request = try VoiceWordCommand(args)
      let key = VoiceProfile.vocabularyKey(request.word.spelling)
      let original = dictionary.words.first {
        $0.bundle == request.word.bundle && VoiceProfile.vocabularyKey($0.spelling) == key
      }
      proposal = .word(request, original: original)
    } else {
      throw CommandError("Invalid voice request")
    }
  }

  @discardableResult
  package func acceptChange(shareWord: Bool = false) -> Bool {
    guard let proposal, proposal.canAccept(shareWord: shareWord) else { return false }
    switch proposal {
    case .reset: resetOverrides()
    case .cancelDownload(let choice): if choice == downloading { cancelDownload() }
    case .setting(let key, let value): try? overrides.set(key, value)
    case .word(let request, let original, _):
      do {
        if request.remove {
          guard let original else { return false }
          try dictionary.remove(original)
        } else {
          try dictionary.save(request.word, replacing: original)
        }
      } catch { return false }
    case .download(.apple, let locale): Task { await prepare(locale) }
    case .download(let model, _): download(model)
    }
    self.proposal = nil
    return true
  }
}

extension VoiceOverrides {
  mutating func set(_ key: String, _ value: String) throws {
    switch key {
    case "model" where VoiceChoice(rawValue: value) != nil: model = VoiceChoice(rawValue: value)
    case "locale": locale = try VoiceProfile.speechLocale(value)
    case "punctuation" where VoiceProfile.Punctuation(rawValue: value) != nil:
      punctuation = VoiceProfile.Punctuation(rawValue: value)
    case "language": language = try AppLanguage(value)
    case "playback": playback = try PlaybackMode(value)
    case "playback_volume": playbackVolume = try PlaybackMode.volume(value)
    case "rewrite" where ["off", "chatgpt"].contains(value): rewrite = value == "chatgpt"
    default: throw CommandError("Invalid temporary voice setting")
    }
  }
}
