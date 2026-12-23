import Foundation
import HyprIPC

package struct WordDraft: Identifiable {
  package let id = UUID()
  package let original: VoiceWord?
  package var allApps = true { didSet { if allApps != oldValue { cloud = false } } }
  package var bundle = "" { didSet { if bundle != oldValue { cloud = false } } }
  package var spelling = "" { didSet { if spelling != oldValue { cloud = false } } }
  package var variants = ""
  package var favorite = false
  package var cloud = false

  package init(editing word: VoiceWord? = nil, fromLua: Bool = false) {
    original = fromLua ? nil : word
    guard let word else { return }
    allApps = word.bundle == "*"
    bundle = allApps ? "" : word.bundle
    spelling = word.spelling
    variants = word.variants.joined(separator: "\n")
    favorite = word.favorite == true
    cloud = !fromLua && word.cloud
  }

  package var word: VoiceWord? {
    guard allApps || bundle != "*" else { return nil }
    let lines = variants.split(whereSeparator: \.isNewline)
      .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    return try? VoiceWord(
      bundle: allApps ? "*" : bundle, spelling: spelling, variants: lines, cloud: cloud,
      favorite: favorite ? true : nil)
  }
}

extension Array where Element == VoiceWord {
  package func matchingWords(_ query: String) -> [VoiceWord] {
    let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
    return filter { word in
      search.isEmpty || word.spelling.localizedStandardContains(search)
        || word.bundle.localizedStandardContains(search)
        || word.variants.contains { $0.localizedStandardContains(search) }
    }.sorted { $0.spelling.localizedStandardCompare($1.spelling) == .orderedAscending }
  }
}
