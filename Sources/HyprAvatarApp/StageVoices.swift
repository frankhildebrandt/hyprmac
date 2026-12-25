import Foundation
import HyprAvatarControl

/// The choices for the voice of the figure.
extension StageActions {
  var voiceModels: [StageAction] {
    VoiceModel.offered.map { choice($0.title, "model", $0.rawValue, isOn: $0 == voice?.model) }
  }

  /// In the alphabet of the reader.
  var languages: [StageAction] {
    let locale = text.locale
    let named = VoiceList.languages.map {
      (code: $0, title: locale.localizedString(forIdentifier: $0) ?? $0)
    }
    return named.sorted { $0.title.compare($1.title, locale: locale) == .orderedAscending }
      .map { choice($0.title, "language", $0.code, isOn: $0.code == voice?.language) }
  }

  func speakers(female: Bool) -> [StageAction] {
    Speaker.all.filter { $0.isFemale == female }
      .map { choice($0.name, "voice", $0.name, isOn: $0.name == voice?.speaker) }
  }

  /// The voices that the user has saved in ChatGPT.
  var ownVoices: [StageAction] {
    ownVoiceList.map { choice($0.title, "voice", $0.id, isOn: $0.id == voice?.speaker) }
  }

  var reloadOwnVoices: StageAction { StageAction(text("Reload Own Voices"), .listVoices) }

  private func choice(_ title: String, _ field: String, _ value: String, isOn: Bool)
    -> StageAction
  {
    StageAction(title, .setVoice, #"{"\#(field)":"\#(value)"}"#, isOn: isOn)
  }
}
