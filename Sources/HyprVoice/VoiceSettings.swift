import Foundation
import HyprConfig
import HyprIPC

package enum VoiceModel: String, CaseIterable, Sendable {
  case apple, whisper, parakeet, openai, external
  case appleDictation = "apple-dictation"
  case openaiLive = "openai-live"
  case groqWhisper = "groq-whisper-large-v3"
  case groqTurbo = "groq-whisper-large-v3-turbo"

  package var sampleRate: Int { self == .openaiLive ? 24_000 : Recording.sampleRate }
  var audioProvider: VoiceKey? { self == .openaiLive ? .openai : upload?.provider }
  var appleSpeech: AppleSpeech? {
    switch self {
    case .apple: .standard
    case .appleDictation: .dictation
    default: nil
    }
  }
  var streamsFinalText: Bool { appleSpeech != nil || self == .openaiLive }
}

package enum PlaybackMode: String, CaseIterable, Sendable {
  case off, lower, pause

  init(_ value: String) throws {
    guard let mode = Self(rawValue: value) else {
      throw CommandError("Expected off, lower or pause")
    }
    self = mode
  }

  static func volume(_ value: String) throws -> Double {
    guard let level = Double(value), (0...1).contains(level) else {
      throw CommandError("Expected playback_volume between 0 and 1")
    }
    return level
  }
}

package struct VoiceProfile: Equatable, Sendable {
  package var model = VoiceModel.apple
  package internal(set) var context = FieldContext.local
  package internal(set) var playback = PlaybackMode.lower
  package internal(set) var playbackVolume = 0.4
  package internal(set) var rewrite = false
  package internal(set) var modes: [VoiceMode] = []
  var mode: String?
  var punctuation = Punctuation.keep
  var newline: String?
  var vocabulary: [String: String] = [:]
  package internal(set) var dictionaryWords: [String] = []
  var frequencies: [String: UInt32] = [:]
  var cloudEntries: [VoiceWord] = []
  package var cloudWords: [String] { cloudEntries.map(\.spelling) }
  package var locale = Locale.current.identifier(.bcp47)
}

package struct VoiceSettings: Sendable {
  package var local = LocalModels()
  var overrides = VoiceOverrides()
  package var language: AppLanguage?
  package var bindings: [String: [String]] = [:]
  private var bindingLines: [String: String] = [:]

  package init() {}
  private var defaults = VoiceProfile()
  private var apps: [String: VoiceProfile] = [:]

  private var names: [String: [String: String]] = [:]
  package internal(set) var modes = VoiceMode.builtIn
  package internal(set) var activation: ActivationPhrase?
  package internal(set) var words: [VoiceWord] = []
  var sharingPaused = false
  private(set) var contextApps: Set<String> = []
  var personalContexts: [String: FieldContext] = [:]
  var contextPaused = false
  var ruleFiles: (lua: URL, dictionary: URL, context: URL)?

  var vocabularyScopes: Set<String> {
    Set(words.map(\.bundle)).union(names.keys).subtracting(["*"])
  }

  func context(for bundle: String) -> FieldContext {
    if contextPaused { return .off }
    return personalContexts[bundle] ?? apps[bundle]?.context ?? defaults.context
  }

  package func profile(for bundle: String) -> VoiceProfile {
    var profile = apps[bundle] ?? defaults
    overrides.apply(to: &profile)
    profile.context = context(for: bundle)
    profile.modes = modes
    if profile.rewrite, let index = modes.firstIndex(where: { $0.id == VoiceMode.proofread }) {
      profile.modes[index].engine = .chatgpt
    }
    for scope in [bundle, "*"] {
      for word in words where word.bundle == scope { profile.add(word) }
      profile.vocabulary.merge(names[scope, default: [:]]) { first, _ in first }
    }
    if sharingPaused { profile.cloudEntries = [] }
    return profile
  }

  package static func read(_ url: URL) throws -> VoiceSettings {
    guard FileManager.default.fileExists(atPath: url.path) else { return VoiceSettings() }
    let declarations = try LuaReader.declarations(
      in: url, program: VoiceDeclarations.program)
    var line: String?
    do { return try collect(declarations, line: &line) } catch let error as CommandError {
      throw LuaFault.at(line, error.reason)
    }
  }

  /// The messages must not contain values. The line stays at the declaration that failed.
  private static func collect(_ declarations: [LuaDeclaration], line: inout String?) throws
    -> VoiceSettings
  {
    var settings = VoiceSettings()
    var keys = Set<Shortcut>()
    for declaration in declarations where declaration.fields.first == "bind" {
      let row = declaration.fields
      line = declaration.line
      guard row.count == 3 else { throw CommandError("Expected key and voice action") }
      let key = row[1].lowercased()
      let hold = row[2] == "voice.hold"
      let shortcut = try? Shortcut(key)
      let modeKey = key == Self.modeKeyName && row[2] == VoiceCommand.mode.rawValue
      guard shortcut != nil || key == "rightalt" || modeKey else {
        throw CommandError("Invalid shortcut")
      }
      guard
        hold ? !settings.bindings.values.contains([row[2]]) : VoiceCommand(rawValue: row[2]) != nil,
        shortcut.map({ keys.insert($0).inserted }) ?? (hold || modeKey)
      else { throw CommandError("Invalid or duplicate voice binding") }
      settings.bindings[key] = [row[2]]
      settings.bindingLines[key] = line
    }
    if settings.modeKey && !settings.rightOption {
      line = settings.bindingLines[modeKeyName]
      throw CommandError("The mode key needs voice.hold on rightalt")
    }
    for declaration in declarations where declaration.fields.first == "mode" {
      line = declaration.line
      try settings.applyMode(declaration.fields)
    }
    for declaration in declarations where declaration.fields.first == "option" {
      let row = declaration.fields
      line = declaration.line
      guard row.count == 3 else { throw CommandError("Expected name and value") }
      if row[1] == "mode" { try settings.requireMode(row[2]) }
      switch row[1] {
      case "language": settings.language = try AppLanguage(row[2])
      case "activation": settings.activation = try Self.activation(row[2])
      case "context" where row[2] == "cloud":
        throw CommandError("Cloud context requires an explicit app rule")
      case "whisper_size":
        guard let choice = VoiceChoice(rawValue: "whisper-" + row[2]), choice.engine == .whisper
        else { throw CommandError("Expected tiny, base or small") }
        settings.local.whisperSize = choice
      case "whisper_binary", "whisper_model", "parakeet_binary", "parakeet_model",
        "external_binary":
        try settings.local.setPath(row[1], row[2])
      default: try settings.defaults.apply(row[1], row[2])
      }
    }
    for declaration in declarations where declaration.fields.first == "app" {
      let row = declaration.fields
      line = declaration.line
      guard row.count == 4 else { throw CommandError("Invalid app rule") }
      if row[2] == "context" { settings.contextApps.insert(row[1]) }
      if row[2] == "mode" { try settings.requireMode(row[3]) }
      var profile = settings.apps[row[1]] ?? settings.defaults
      try profile.apply(row[2], row[3])
      settings.apps[row[1]] = profile
    }
    for declaration in declarations where declaration.fields.first == "replace" {
      let row = declaration.fields
      line = declaration.line
      guard row.count == 4, !row[2].isEmpty, row[2].count <= 128, row[3].count <= 256
      else { throw CommandError("Invalid replacement") }
      guard row[1] == "*" || row[1].isBundleID else {
        throw CommandError("Expected * or an exact app bundle ID in replace")
      }
      settings.names[row[1], default: [:]][VoiceProfile.vocabularyKey(row[2])] = row[3]
    }
    let words = declarations.filter { $0.fields.first == "word" }
    for declaration in words {
      let row = declaration.fields
      line = declaration.line
      guard row.count >= 5 else { throw CommandError("Invalid dictionary entry") }
      settings.words.append(
        try VoiceWord(
          bundle: row[1], spelling: row[2], variants: Array(row.dropFirst(5)),
          cloud: row[3] == "true", favorite: row[4] == "true" ? true : nil))
    }
    if let conflict = VoiceWord.conflict(in: settings.words) {
      line = words[conflict].line
      throw CommandError("Conflicting dictionary entries")
    }
    return settings
  }
}

extension VoiceProfile {
  static func speechLocale(_ value: String) throws -> String {
    guard value.wholeMatch(of: /[a-zA-Z]{2,3}([_-][a-zA-Z0-9]{2,8}){0,3}/) != nil
    else { throw CommandError("Expected speech locale such as de-DE") }
    return value.replacingOccurrences(of: "_", with: "-")
  }

  fileprivate mutating func apply(_ option: String, _ value: String) throws {
    switch option {
    case "playback": playback = try PlaybackMode(value)
    case "playback_volume": playbackVolume = try PlaybackMode.volume(value)
    case "context":
      guard let mode = FieldContext(rawValue: value) else {
        throw CommandError("Expected off, local or cloud for context")
      }
      context = mode
    case "model":
      guard let model = VoiceModel(rawValue: value) else { throw CommandError("Unknown model") }
      self.model = model
    case "punctuation":
      guard let mode = Punctuation(rawValue: value) else {
        throw CommandError("Invalid punctuation")
      }
      punctuation = mode
    case "rewrite":
      guard value == "off" || value == "chatgpt" else {
        throw CommandError("Expected off or chatgpt")
      }
      rewrite = value == "chatgpt"
    case "mode": mode = value
    case "newline":
      guard !value.isEmpty, value.count <= 80 else { throw CommandError("Invalid newline phrase") }
      newline = value
    case "locale": locale = try Self.speechLocale(value)
    default: throw CommandError("Unknown voice option")
    }
  }
}

extension VoiceSettings {
  package var speechLocales: [String] {
    if let locale = overrides.locale { return [locale] }
    return [defaults.locale]
      + Set(apps.values.map(\.locale)).subtracting([defaults.locale]).sorted()
  }

  /// The message ends with the shortcut, which is a value from the file.
  func unavailableShortcut(_ error: CommandError) -> CommandError {
    let line = bindingLines.first { error.message.hasSuffix(" " + $0.key) }?.value
    return LuaFault.at(line, "Shortcut unavailable")
  }

  private static func activation(_ value: String) throws -> ActivationPhrase? {
    switch value {
    case "off": nil
    case "on": .standard
    default: try ActivationPhrase(value)
    }
  }

  static let modeKeyName = "rightalt+shift"
  package var modeKey: Bool { bindings[Self.modeKeyName] != nil }
  package var carbon: [String: [String]] {
    bindings.filter { $0.key != "rightalt" && $0.key != Self.modeKeyName }
  }
  package var rightOption: Bool { holdKey == "rightalt" }
  package var holdKey: String? { bindings.first { $0.value == ["voice.hold"] }?.key }
}
