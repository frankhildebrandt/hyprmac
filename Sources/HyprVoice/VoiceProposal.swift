import Foundation
import HyprConfig
import HyprIPC

package enum VoiceProposal: Identifiable {
  case reset
  case cancelDownload(VoiceChoice)
  case download(VoiceChoice, String)
  case setting(String, String)

  package var id: String {
    switch self {
    case .reset: "voice.reset"
    case .cancelDownload(let model): "voice.cancel_download " + model.rawValue
    case .download(let model, let locale): model.title + (model == .apple ? " · " + locale : "")
    case .setting(let key, let value): key + " = " + value
    }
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
    } else {
      throw CommandError("Invalid voice request")
    }
  }

  package func acceptChange() {
    defer { proposal = nil }
    switch proposal {
    case .reset: resetOverrides()
    case .cancelDownload(let choice): if choice == downloading { cancelDownload() }
    case .setting(let key, let value): try? overrides.set(key, value)
    case .download(.apple, let locale): Task { await prepare(locale) }
    case .download(let model, _): download(model)
    case nil: break
    }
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
