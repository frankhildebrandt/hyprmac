import Foundation
import HyprConfig
import HyprIPC

/// Detect replacements, in-place writes and permission changes without reading file contents.
struct VoiceRuleVersion: Equatable {
  private let inode: ino_t
  private let seconds: time_t
  private let nanoseconds: Int

  init?(_ url: URL, followLinks: Bool = true) {
    var file = stat()
    let result = followLinks ? stat(url.path, &file) : lstat(url.path, &file)
    guard result == 0 || errno == ENOENT else { return nil }
    inode = file.st_ino
    seconds = file.st_ctimespec.tv_sec
    nanoseconds = file.st_ctimespec.tv_nsec
  }
}

extension VoiceSetup {
  package func watchDictionary() throws -> ConfigWatch {
    try watchRules(dictionary.file) { [weak self] in self?.dictionary.reload() }
  }

  package func watchContexts() throws -> ConfigWatch {
    try watchRules(contexts.file) { [weak self] in self?.contexts.reload() }
  }

  /// Directory events also include every diagnostic write. Reload only the affected rules.
  private func watchRules(_ file: URL, reload: @escaping @MainActor () -> Void) throws
    -> ConfigWatch
  {
    let watch = ConfigWatch(privateFile: true)
    var previous = VoiceRuleVersion(file, followLinks: false)
    try watch.start(file) {
      let current = VoiceRuleVersion(file, followLinks: false)
      guard current == nil || current != previous else { return }
      previous = current
      reload()
    }
    return watch
  }

  /// Keep the last working setup on failure, but never reuse stale permission to send words.
  /// The error names the line and the reason, never the source of the file.
  package func loadConfiguration(
    _ file: URL, register: ([String: [String]]) throws -> Void = { _ in }
  ) throws {
    dictionary.reload()
    contexts.reload()
    do {
      var next = try VoiceSettings.read(file)
      next.ruleFiles = (file, dictionary.file, contexts.file)
      do { try register(next.carbon) } catch let error as CommandError {
        throw next.unavailableShortcut(error)
      }
      configError = nil
      settings = next
      effective.pruneUsage()
    } catch {
      configError = error.localizedDescription
      settingsChanged(effective)
      throw CommandError(error.localizedDescription)
    }
  }
}

extension VoiceSettings {
  var ruleVersions: [VoiceRuleVersion]? {
    guard let ruleFiles else { return [] }
    guard let lua = VoiceRuleVersion(ruleFiles.lua),
      let dictionary = VoiceRuleVersion(ruleFiles.dictionary),
      let context = VoiceRuleVersion(ruleFiles.context)
    else { return nil }
    return [lua, dictionary, context]
  }

  /// Put personal rules above Lua. A damaged file must not grant anything.
  mutating func add(
    _ dictionary: VoiceDictionary, _ contexts: ContextRules, _ overrides: VoiceOverrides
  ) {
    words = dictionary.words + words
    sharingPaused = dictionary.invalid
    personalContexts = contexts.modes
    contextPaused = contexts.invalid
    self.overrides = overrides
  }

  /// Re-read permissions before the first field access and upload, even during deferred reloads.
  @concurrent func currentRules(for bundle: String) async -> VoiceProfile? {
    guard let ruleFiles else { return profile(for: bundle) }
    guard var current = try? Self.read(ruleFiles.lua) else { return nil }
    var personal = VoiceDictionary(file: ruleFiles.dictionary)
    var contexts = ContextRules(file: ruleFiles.context)
    personal.reload()
    contexts.reload()
    current.add(personal, contexts, overrides)
    return current.profile(for: bundle)
  }

  package static func install(_ template: URL, at destination: URL) throws {
    _ = try read(template)
    try FileManager.default.createDirectory(
      at: destination.deletingLastPathComponent(),
      withIntermediateDirectories: true)
    try Data(contentsOf: template).write(to: destination, options: .withoutOverwriting)
  }
}
