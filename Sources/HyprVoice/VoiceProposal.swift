import Foundation
import HyprConfig
import HyprIPC

package enum VoiceProposal: Identifiable {
  case reset
  case resetUsage
  case context(ContextChange)
  case cancelDownload(VoiceChoice)
  case download(VoiceChoice, String)
  case setting(String, String)
  case word(VoiceWordCommand, original: VoiceWord?, id: UUID = UUID())

  package var id: String {
    switch self {
    case .reset: "voice.reset"
    case .resetUsage: "voice.reset_usage"
    case .context(let change): change.id.uuidString
    case .cancelDownload(let model): "voice.cancel_download " + model.rawValue
    case .download(let model, let locale):
      model.title + (model.engine.appleSpeech != nil ? " · " + locale : "")
    case .setting(let key, let value): key + " = " + value
    case .word(_, _, let id): id.uuidString
    }
  }

  func canAccept(shareWord: Bool, shareContext: Bool, settings: VoiceSettings) -> Bool {
    if case .context(let change) = self {
      return change.effective(in: settings) != .cloud || shareContext
    }
    guard case .word(let request, let original, _) = self else { return true }
    return request.needsExistingEntry ? original != nil : !request.needsSharingConsent || shareWord
  }
}

extension VoiceSetup {
  package func offer(_ args: [String]) throws {
    guard proposal == nil, wordEditor == nil else {
      throw CommandError("Finish the open change in the HyprVoice settings first")
    }
    if args == ["voice.reset"] {
      proposal = .reset
    } else if args == ["voice.reset_usage"] {
      proposal = .resetUsage
    } else if args == ["voice.cancel_download"], let downloading {
      proposal = .cancelDownload(downloading)
    } else if args.count == 2, args[0] == "voice.download",
      let model = VoiceChoice(rawValue: args[1]),
      model.engine.appleSpeech != nil || model.pack != nil
    {
      proposal = .download(model, effective.profile(for: "").locale)
    } else if args.count == 3, args[0] == "voice.context" {
      guard !contexts.invalid else {
        throw CommandError("Check ~/.hyprvoice/field-context.json")
      }
      let mode = FieldContext(rawValue: args[2])
      guard args[1].isBundleID, mode != nil || args[2] == "lua"
      else { throw CommandError("Expected an app bundle ID and off, local, cloud or lua") }
      contextSaveFailed = false
      proposal = .context(
        ContextChange(bundle: args[1], mode: mode, previous: contexts.modes[args[1]]))
    } else if args.count == 3, args[0] == "voice.preference" {
      if args[1] == "mode" { try settings.requireMode(args[2]) }
      var trial = overrides
      try trial.set(args[1], args[2])
      proposal = .setting(args[1], args[2])
    } else if args.first?.hasPrefix("voice.word.") == true {
      var request = try VoiceWordCommand(args)
      let original = dictionary.entry(for: request.word)
      request.editing(original)
      proposal = .word(request, original: original)
    } else {
      throw CommandError("Invalid voice request")
    }
  }

  @discardableResult
  package func acceptChange(shareWord: Bool = false, shareContext: Bool = false) -> Bool {
    guard let proposal,
      proposal.canAccept(shareWord: shareWord, shareContext: shareContext, settings: settings)
    else { return false }
    switch proposal {
    case .context(let change):
      guard saveContext(change) else { return false }
    case .reset: resetOverrides()
    case .resetUsage: guard resetUsage() else { return false }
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
    case .download(let model, let locale):
      if let apple = model.engine.appleSpeech {
        Task { await prepare(apple, language: locale) }
      } else {
        download(model)
      }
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
    case "mode": mode = value
    case "activation" where ["on", "off"].contains(value): activation = value == "on"
    default: throw CommandError("Invalid temporary voice setting")
    }
  }
}
