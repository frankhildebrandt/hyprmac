import CryptoKit
import Foundation
import HyprDictation
import HyprIPC

struct WordUsage {
  private typealias Counts = [String: [String: UInt32]]
  private static let limit = 4096
  private let storage: VoiceRulesFile

  init(dictionary: URL) {
    storage = VoiceRulesFile(
      file: dictionary.deletingLastPathComponent().appending(path: "word-usage.json"))
  }

  var version: VoiceRuleVersion? { VoiceRuleVersion(storage.file) }

  private func digest(_ value: String) -> String {
    Data(SHA256.hash(data: Data(value.utf8))).base64EncodedString()
  }

  /// A different scope or different variants identify a new rule. Favorites do not.
  private func key(_ word: VoiceWord) -> String {
    digest(([word.bundle, word.spelling] + word.variants).joined(separator: "\0"))
  }

  private func checkDirectory() throws {
    var info = stat()
    guard lstat(storage.file.deletingLastPathComponent().path, &info) == 0,
      info.st_uid == getuid(), info.st_mode & S_IFMT == S_IFDIR, info.st_mode & 0o777 == 0o700
    else { throw CocoaError(.fileReadNoPermission) }
  }

  func reset() throws {
    try checkDirectory()
    try storage.write(Counts())
  }

  private func read() throws -> Counts {
    try checkDirectory()
    let counts = try storage.read(default: Counts()) { counts in
      counts.values.reduce(counts.count) { $0 + $1.count }
    }
    func valid(_ key: String) -> Bool { Data(base64Encoded: key)?.count == 32 }
    guard counts.values.reduce(0, { $0 + $1.count }) <= Self.limit,
      counts.allSatisfy({ app, words in
        valid(app) && !words.isEmpty && words.allSatisfy { valid($0.key) && $0.value > 0 }
      })
    else { throw CocoaError(.fileReadCorruptFile) }
    return counts
  }

  /// Keep only counters whose exact dictionary rule still applies in the target app.
  func prune(using settings: VoiceSettings) throws {
    let saved = try read()
    guard !saved.isEmpty else { return }
    let global = Set(settings.profile(for: "").cloudEntries.map(key))
    var scopes: [String: String] = [:]
    for bundle in settings.vocabularyScopes { scopes[digest(bundle)] = bundle }
    var next = Counts()
    for (app, words) in saved {
      let keys = scopes[app].map { Set(settings.profile(for: $0).cloudEntries.map(key)) } ?? global
      let kept = words.filter { keys.contains($0.key) }
      if !kept.isEmpty { next[app] = kept }
    }
    if saved != next { try storage.write(next) }
  }

  func frequencies(for bundle: String, entries: [VoiceWord]) -> [String: UInt32] {
    guard let counts = try? read()[digest(bundle)] else { return [:] }
    var result: [String: UInt32] = [:]
    for entry in entries { result[entry.spelling] = counts[key(entry)] }
    return result
  }

  func record(_ found: Set<String>, in bundle: String, profile: VoiceProfile) throws {
    guard !profile.cloudEntries.isEmpty else { return }
    var counts = try read()
    var available = Self.limit - counts.values.reduce(0) { $0 + $1.count }
    let app = digest(bundle)
    for entry in profile.cloudEntries where found.contains(entry.spelling) {
      let word = key(entry)
      let count = counts[app]?[word] ?? 0
      if count == 0 {
        guard available > 0 else { continue }
        available -= 1
      }
      if count < .max { counts[app, default: [:]][word] = count + 1 }
    }
    try storage.write(counts)
  }
}

extension VoiceSetup {
  func resetUsage() -> Bool {
    do {
      try WordUsage(dictionary: dictionary.file).reset()
      return true
    } catch { return false }
  }
}

extension VoiceSettings {
  /// Reset replaces the usage file atomically, invalidating in-flight increments.
  var usageVersions: [VoiceRuleVersion]? {
    guard let usage, let version = usage.version, let rules = ruleVersions else { return nil }
    return rules + [version]
  }

  func pruneUsage() {
    if !sharingPaused { try? usage?.prune(using: self) }
  }

  var usage: WordUsage? { ruleFiles.map { WordUsage(dictionary: $0.dictionary) } }
}

extension VoiceRuntime {
  /// Only completed deliveries with unchanged grants can contribute to future Groq hints.
  func recordUsage(_ text: String, for app: Target, versions: [VoiceRuleVersion]?) async {
    guard app.identified, ContextRules.valid(app.bundle), let usage = settings.usage,
      let versions, versions == settings.usageVersions, var profile = state.profile,
      !profile.cloudEntries.isEmpty
    else { return }
    let found = profile.matchedSpellings(in: text)
    guard !found.isEmpty else { return }
    guard let current = await settings.currentRules(for: app.bundle),
      !Task.isCancelled, versions == settings.usageVersions
    else { return }
    let eligible = Set(current.cloudEntries).intersection(
      settings.profile(for: app.bundle).cloudEntries)
    profile.cloudEntries.removeAll { !eligible.contains($0) }
    try? usage.record(found, in: app.bundle, profile: profile)
  }
}
