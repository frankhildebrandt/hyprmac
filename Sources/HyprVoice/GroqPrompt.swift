import Foundation
import HyprIPC

extension VoiceProfile {
  /// Count bytes including separators as a conservative upper bound on Whisper tokens.
  func groqPrompt(context: String?) -> String {
    var prompt = ""
    let line = cloudContext(context)
    let matches = line.map(matchedSpellings) ?? []
    func rank(_ word: VoiceWord) -> (Int, Int, Int) {
      (
        matches.contains(word.spelling) ? 1 : 0, word.bundle == "*" ? 0 : 1,
        word.favorite == true ? 1 : 0
      )
    }
    let ranked = cloudEntries.sorted { rank($0) > rank($1) }
    let reserved = line.map { min(96, $0.utf8.count) + 1 } ?? 0
    for entry in ranked {
      let word = entry.spelling
      let next = prompt.isEmpty ? word : ", " + word
      if prompt.utf8.count + next.utf8.count <= 224 - reserved { prompt += next }
    }
    guard let line else { return prompt }
    let separator = prompt.isEmpty ? "" : "\n"
    var bytes = 224 - prompt.utf8.count - separator.utf8.count
    var start = line.endIndex
    while start > line.startIndex {
      let previous = line.index(before: start)
      bytes -= line[previous..<start].utf8.count
      if bytes < 0 { break }
      start = previous
    }
    let suffix = line[start...].trimmingCharacters(in: .whitespaces)
    return suffix.isEmpty ? prompt : prompt + separator + suffix
  }
}
