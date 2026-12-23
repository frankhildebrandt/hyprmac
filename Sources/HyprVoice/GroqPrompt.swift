import Foundation
import HyprDictation
import HyprIPC

extension VoiceProfile {
  /// Count bytes including separators as a conservative upper bound on Whisper tokens.
  func groqPrompt(context: String?) -> String {
    var prompt = ""
    let line = cloudContext(context)
    let matches: Set<String> =
      line.map { line in
        let clipped =
          context?.utf16.count == FieldReader.utf16Limit && context?.first?.isWhitespace == false
        return matchedSpellings(in: line, clipped: clipped)
      } ?? []
    func rank(_ word: VoiceWord) -> (Int, Int, Int, UInt32) {
      (
        matches.contains(word.spelling) ? 1 : 0, word.bundle == "*" ? 0 : 1,
        word.favorite == true ? 1 : 0, frequencies[word.spelling] ?? 0
      )
    }
    let ranked = cloudEntries.sorted { rank($0) > rank($1) }
    let tail = sentenceEnd(line, fitting: 96)
    let reserved = tail.isEmpty ? 0 : tail.utf8.count + 1
    for entry in ranked {
      let word = entry.spelling
      let next = prompt.isEmpty ? word : ", " + word
      if prompt.utf8.count + next.utf8.count <= 224 - reserved { prompt += next }
    }
    let separator = prompt.isEmpty ? "" : "\n"
    let suffix = sentenceEnd(line, fitting: 224 - prompt.utf8.count - separator.utf8.count)
    return suffix.isEmpty ? prompt : prompt + separator + suffix
  }

  private func sentenceEnd(_ line: String?, fitting limit: Int) -> String {
    guard let line else { return "" }
    var bytes = limit
    var start = line.endIndex
    while start > line.startIndex {
      let previous = line.index(before: start)
      bytes -= line[previous..<start].utf8.count
      if bytes < 0 { break }
      start = previous
    }
    let suffix = line[start...].trimmingCharacters(in: .whitespaces)
    return start != line.startIndex && suffix.count == 1 ? "" : suffix
  }
}
