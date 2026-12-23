import Foundation
import HyprIPC

package struct VoiceDictionary {
  package static let location = Endpoint.voice.directory(session: nil)
    .appending(path: "dictionary.json")
  let file: URL
  package private(set) var words: [VoiceWord] = []
  package private(set) var invalid = false

  init(file: URL) { self.file = file }

  package func entry(for word: VoiceWord) -> VoiceWord? {
    let key = VoiceProfile.vocabularyKey(word.spelling)
    return words.first {
      $0.bundle == word.bundle && VoiceProfile.vocabularyKey($0.spelling) == key
    }
  }

  package mutating func reload() {
    do {
      let saved = try VoiceRulesFile(file: file).read(default: [VoiceWord]()) { words in
        words.reduce(0) { $0 + ($1.favorite == nil ? 4 : 5) }
      }
      try VoiceWord.validate(saved)
      words = saved
      invalid = false
    } catch {
      invalid = true
    }
  }

  package mutating func save(_ word: VoiceWord, replacing original: VoiceWord? = nil) throws {
    var updated = words
    if let original {
      guard let index = words.firstIndex(of: original) else { throw CocoaError(.fileReadUnknown) }
      updated[index] = word
    } else {
      updated.append(word)
    }
    try write(updated)
  }

  package mutating func remove(_ word: VoiceWord) throws {
    guard words.contains(word) else { throw CocoaError(.fileReadUnknown) }
    try write(words.filter { $0 != word })
  }

  /// Never let a stale edit overwrite a newer decision or a file we cannot read.
  private mutating func write(_ updated: [VoiceWord]) throws {
    let previous = words
    reload()
    guard !invalid, words == previous else { throw CocoaError(.fileReadCorruptFile) }
    try VoiceWord.validate(updated)
    try VoiceRulesFile(file: file).write(updated)
    words = updated
  }
}
