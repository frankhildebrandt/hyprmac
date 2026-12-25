/// Who makes a voice. The models of a provider speak only with the voices of the same provider.
package enum VoiceProvider: CaseIterable, Sendable {
  case google, openAI, elevenLabs

  /// The first one speaks if a choice names only the voice.
  package var models: [VoiceModel] {
    switch self {
    case .google: VoiceModel.offered
    case .openAI: [.sound]
    case .elevenLabs: [.eleven, .elevenFlash]
    }
  }

  /// The provider of this voice. Names belong to Google, the others have IDs.
  init?(speaker: String) {
    if Speaker.all.contains(where: { $0.name == speaker }) {
      self = .google
    } else if Voice.isOwn(speaker) {
      self = .openAI
    } else if Voice.isEleven(speaker) {
      self = .elevenLabs
    } else {
      return nil
    }
  }
}
