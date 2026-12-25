import Foundation
import HyprDictation

extension VoiceRuntime {
  /// Only the raw transcript may leave the device. Apply local terms and line breaks afterwards.
  func revise(
    _ raw: String, as mode: VoiceMode, with rewrite: Rewriter, for app: Target, id: UUID
  ) async -> String {
    let valid = permission(for: app, id: id)
    guard raw.utf8.count <= DictationText.byteLimit,
      !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      await valid(),
      let result = try? await rewrite(raw, valid).trimmingCharacters(in: .whitespacesAndNewlines),
      !result.isEmpty, result.utf8.count <= DictationText.byteLimit,
      !result.unicodeScalars.contains(where: {
        $0 != "\n" && CharacterSet.controlCharacters.contains($0)
      }),
      !mode.keepsLines
        || result.utf8.count(where: { $0 == 10 }) == raw.utf8.count(where: { $0 == 10 })
    else { return raw }
    return result
  }
}
