import Foundation
import HyprDictation

package enum FieldContext: String, Codable, Sendable {
  case off, local, cloud
}

extension VoiceProfile {
  /// Keep manual spellings first. Group adjacent names so the recognizer gets one phrase.
  package func appleHints(before text: String?) -> [String] {
    var hints = Array(dictionaryWords.prefix(100))
    guard model == .appleDictation, context != .off, let text, hints.count < 100 else {
      return hints
    }
    var seen = Set(vocabulary.keys)
    var words = text.split { !$0.isLetter && !$0.isNumber }
    if text.utf16.count == FieldReader.utf16Limit, words.first?.startIndex == text.startIndex {
      words.removeFirst()
    }
    while hints.count < 100, let last = words.popLast() {
      guard (2...48).contains(last.count), last.contains(where: \.isUppercase) else { continue }
      var hint = String(last)
      if let first = words.last, (2...48).contains(first.count),
        first.first?.isUppercase == true, last.first?.isUppercase == true,
        text[first.endIndex..<last.startIndex] == " "
      {
        words.removeLast()
        hint = first + " " + last
      }
      if seen.insert(Self.vocabularyKey(hint)).inserted { hints.append(hint) }
    }
    return hints
  }
}

extension VoiceProfile {
  var usesFieldContext: Bool {
    if model == .appleDictation { return context != .off && dictionaryWords.count < 100 }
    return context == .cloud && model.audioProvider != nil
  }

  func cloudContext(_ text: String?) -> String? {
    guard context == .cloud, model.audioProvider != nil, let text,
      text.utf16.count <= FieldReader.utf16Limit
    else {
      return nil
    }
    let line = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    return line.isEmpty ? nil : line
  }
}

extension VoiceProfile {
  /// Only narrow the grants from the start of this dictation.
  mutating func restrictHints(to current: VoiceProfile?) {
    guard let current, model == current.model else {
      context = .off
      cloudEntries = []
      return
    }
    if current.context != context { context = .off }
    if model.audioProvider == .openai {
      let allowed = Set(current.cloudWords)
      cloudEntries.removeAll { !allowed.contains($0.spelling) }
    } else {
      let allowed = Set(current.cloudEntries)
      cloudEntries.removeAll { !allowed.contains($0) }
    }
  }
}

extension VoiceRuntime {
  /// Only use grants that are still valid after all file, accessibility and IPC calls.
  func hints(for original: VoiceProfile, app: Target, id: UUID) async throws
    -> (VoiceProfile, String?)
  {
    let cloud = original.model.audioProvider != nil
    guard original.usesFieldContext || (cloud && !original.cloudEntries.isEmpty) else {
      if original.model.upload != nil, !(await permission(for: app, id: id)()) {
        throw VoiceFailure.noTarget
      }
      return (original, nil)
    }

    var profile = original
    let versions = settings.ruleVersions
    func narrow() {
      guard let versions, versions == settings.ruleVersions else {
        profile.restrictHints(to: nil)
        return
      }
      profile.restrictHints(to: settings.profile(for: app.bundle))
    }
    profile.restrictHints(to: await settings.currentRules(for: app.bundle))
    narrow()
    var excerpt: String?
    if profile.usesFieldContext, app.identified, await permission(for: app, id: id)() {
      narrow()
      if profile.usesFieldContext {
        if let ticket = app.ticket {
          excerpt = await link?.precedingText(ticket)
        } else {
          excerpt = app.precedingText()
        }
      }
    }
    if cloud, !(await permission(for: app, id: id)()) { throw VoiceFailure.noTarget }
    if profile.model.audioProvider == .groq, app.identified, !profile.cloudEntries.isEmpty {
      profile.frequencies =
        settings.usage?.frequencies(for: app.bundle, entries: profile.cloudEntries) ?? [:]
    }
    narrow()
    guard profile.usesFieldContext, state.dictation.id == id, !Task.isCancelled else {
      return (profile, nil)
    }
    return (profile, excerpt)
  }
}
