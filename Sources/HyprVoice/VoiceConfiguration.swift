import Foundation
import HyprConfig
import HyprIPC

extension VoiceSetup {
  package func watchDictionary() throws -> ConfigWatch {
    let watch = ConfigWatch(compareContents: false)
    try watch.start(dictionary.file) { [weak self] in self?.dictionary.reload() }
    return watch
  }

  /// Keep the last working setup on failure, but never reuse stale permission to send words.
  package func loadConfiguration(
    _ file: URL, register: ([String: [String]]) throws -> Void = { _ in }
  ) throws {
    dictionary.reload()
    do {
      var next = try VoiceSettings.read(file)
      next.wordFiles = (file, dictionary.file)
      try register(next.carbon)
      invalid = false
      settings = next
    } catch {
      invalid = true
      settingsChanged(effective)
      throw CommandError("Check Lua configuration, LuaJIT and shortcut conflicts")
    }
  }
}

extension VoiceSettings {
  /// Read both sources before sending, even if a running dictation deferred the normal reload.
  @concurrent func allowedWords(for bundle: String) async -> Set<String> {
    let active = Set(profile(for: bundle).cloudWords)
    guard !active.isEmpty, let wordFiles else { return active }
    var personal = VoiceDictionary(file: wordFiles.dictionary)
    personal.reload()
    guard !personal.invalid, var current = try? Self.read(wordFiles.lua) else { return [] }
    current.words = personal.words + current.words
    return active.intersection(current.profile(for: bundle).cloudWords)
  }

  package static func install(_ template: URL, at destination: URL) throws {
    _ = try read(template)
    try FileManager.default.createDirectory(
      at: destination.deletingLastPathComponent(),
      withIntermediateDirectories: true)
    try Data(contentsOf: template).write(to: destination, options: .withoutOverwriting)
  }
}
