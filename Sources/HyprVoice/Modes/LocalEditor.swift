import Foundation
import FoundationModels

/// Edits a transcript with the language model of Apple Intelligence. No text leaves the Mac.
enum LocalEditor {
  /// A structured answer keeps the model from replying to a dictated question.
  @Generable struct Edit {
    @Guide(
      description: "The dictated text after editing, with the same questions and requests")
    var text: String
  }

  static func rewriter(for mode: VoiceMode, spoken: String) -> VoiceRuntime.Rewriter? {
    let model = SystemLanguageModel(guardrails: .permissiveContentTransformations)
    guard model.isAvailable, model.supportsLocale(Locale(identifier: mode.locale ?? spoken))
    else { return nil }
    let instructions = mode.instructions(spoken: spoken)
    return { words, _ in
      try await edit(words, with: model, instructions: instructions)
    }
  }

  /// A bounded answer also ends a model that repeats itself.
  /// `sampling` is the only label that both the SDK of the CI and the current one accept.
  private static func edit(
    _ words: String, with model: SystemLanguageModel, instructions: String
  ) async throws -> String {
    try await ModelDeadline.run {
      let session = LanguageModelSession(model: model, instructions: instructions)
      let options = GenerationOptions(
        sampling: .greedy, maximumResponseTokens: words.count / 2 + 200)
      return try await session.respond(
        to: "Dictated text to edit:\n\"\(words)\"", generating: Edit.self, options: options
      ).content.text
    }
  }
}
