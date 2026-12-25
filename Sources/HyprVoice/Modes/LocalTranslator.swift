import Foundation
import Observation
import Translation

/// Translates with the languages installed in macOS. No text leaves the Mac.
@MainActor @Observable package final class LocalTranslator {
  private struct Pair: Hashable { let source, target: String }
  private var ready: Set<Pair> = []

  package var installed: (String, String) async -> Bool = { source, target in
    await LanguageAvailability().status(
      from: Locale.Language(identifier: source), to: Locale.Language(identifier: target))
      == .installed
  }

  package init() {}

  /// macOS only answers asynchronously, but a dictation has to know its modes at once.
  package func refresh(_ settings: VoiceSettings) async {
    let targets = settings.modes.filter { $0.engine == .translate }.compactMap(\.locale)
    var found: Set<Pair> = []
    for source in settings.speechLocales {
      for target in targets where await installed(source, target) {
        found.insert(Pair(source: source, target: target))
      }
    }
    if !Task.isCancelled { ready = found }
  }

  package func rewriter(from source: String, to target: String) -> VoiceRuntime.Rewriter? {
    guard ready.contains(Pair(source: source, target: target)) else { return nil }
    return { words, _ in try await Self.translate(words, from: source, to: target) }
  }

  private static func translate(
    _ words: String, from source: String, to target: String
  ) async throws -> String {
    try await ModelDeadline.run {
      let session = TranslationSession(
        installedSource: Locale.Language(identifier: source),
        target: Locale.Language(identifier: target))
      return try await session.translate(words).targetText
    }
  }
}
