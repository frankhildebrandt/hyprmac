import Foundation
import Speech

extension AppleSpeech {
  var choice: VoiceChoice { self == .dictation ? .appleDictation : .apple }

  func supported(_ language: String) async -> Locale? {
    let locale = Locale(identifier: language)
    switch self {
    case .standard:
      guard SpeechTranscriber.isAvailable else { return nil }
      return await SpeechTranscriber.supportedLocale(equivalentTo: locale)
    case .dictation:
      return await DictationTranscriber.supportedLocale(equivalentTo: locale)
    }
  }

  /// Preparation is always an explicit user action, separate from starting a recording.
  func install(_ language: String) async throws {
    guard let locale = await supported(language) else { throw VoiceFailure.speechUnavailable }
    let module: any SpeechModule
    switch self {
    case .standard: module = SpeechTranscriber(locale: locale, preset: .progressiveTranscription)
    case .dictation:
      module = DictationTranscriber(locale: locale, preset: .progressiveLongDictation)
    }
    if let request = try await AssetInventory.assetInstallationRequest(supporting: [module]) {
      try await request.downloadAndInstall()
    }
  }
}

extension VoiceSetup {
  func speechStatus() async {
    let languages = await SpeechTranscriber.supportedLocales + DictationTranscriber.supportedLocales
    var ready: [AppleSpeech: Set<String>] = [:]
    for apple in AppleSpeech.allCases {
      let locales =
        await apple == .standard
        ? SpeechTranscriber.installedLocales : DictationTranscriber.installedLocales
      for name in effective.speechLocales {
        if let locale = await apple.supported(name), locales.contains(locale) {
          ready[apple, default: []].insert(name)
        }
      }
    }
    guard !Task.isCancelled else { return }
    speechChoices = languages.map { $0.identifier(.bcp47) }
    prepared = ready
  }

  func prepare(_ apple: AppleSpeech, language: String) async {
    guard preparing == nil else { return }
    preparing = apple
    failed = nil
    defer { preparing = nil }
    do {
      try await apple.install(language)
      await speechStatus()
      if prepared[apple]?.contains(language) != true { failed = language }
    } catch { failed = language }
  }
}
