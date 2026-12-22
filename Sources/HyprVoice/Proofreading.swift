import Foundation
import HyprDictation

extension VoiceRuntime {
  /// Only the raw transcript may leave the device. Apply local terms and line breaks afterwards.
  func revise(_ raw: String, with correct: Proofreader, for app: Target, id: UUID) async -> String {
    let valid: @MainActor () async -> Bool = { [weak self] in
      guard let self, self.state.dictation.id == id, !Task.isCancelled,
        await self.stillFocused(app)
      else { return false }
      return self.state.dictation.id == id && !Task.isCancelled
    }
    guard raw.utf8.count <= 131_072, !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      await valid(),
      let result = try? await correct(raw, valid).trimmingCharacters(in: .whitespacesAndNewlines),
      !result.isEmpty, result.utf8.count <= 131_072,
      !result.unicodeScalars.contains(where: {
        $0 != "\n" && CharacterSet.controlCharacters.contains($0)
      }),
      result.utf8.count(where: { $0 == 10 }) == raw.utf8.count(where: { $0 == 10 })
    else { return raw }
    return result
  }
}
