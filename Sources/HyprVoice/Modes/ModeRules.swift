import HyprConfig
import HyprIPC

extension VoiceSettings {
  static let noMode = "off"

  func knows(mode: String) -> Bool {
    mode == Self.noMode || modes.contains { $0.id == mode }
  }

  func requireMode(_ id: String) throws {
    guard knows(mode: id) else { throw CommandError("Unknown mode") }
  }

  /// Lua sends one row per field and a final row without a field for the finished mode.
  mutating func applyMode(_ row: [String]) throws {
    guard row.count == 2 || row.count == 4 else { throw CommandError("Invalid mode") }
    let index = modes.firstIndex { $0.id == row[1] } ?? modes.endIndex
    if index == modes.endIndex { modes.append(VoiceMode(id: row[1])) }
    if row.count == 4 {
      try modes[index].apply(row[2], row[3])
    } else if !modes[index].complete {
      throw CommandError("A mode needs a title and a prompt, or a locale to translate")
    }
  }
}

extension VoiceMode {
  fileprivate var complete: Bool {
    !title.isEmpty && (engine == .translate ? locale != nil : !task.isEmpty)
  }

  fileprivate mutating func apply(_ field: String, _ value: String) throws {
    switch field {
    case "title":
      guard (1...24).contains(value.count) else { throw CommandError("Invalid mode title") }
      title = value
    case "prompt":
      guard (1...2000).contains(value.count) else { throw CommandError("Invalid mode prompt") }
      task = value
    case "engine":
      guard let engine = Engine(rawValue: value) else {
        throw CommandError("Expected apple, translate or chatgpt")
      }
      self.engine = engine
    case "locale": locale = try VoiceProfile.speechLocale(value)
    default: throw CommandError("Unknown mode option")
    }
  }
}

extension VoiceProfile {
  /// The mode a dictation begins with. It can change while the user speaks.
  package var startMode: VoiceMode? {
    let id = mode ?? (rewrite ? VoiceMode.proofread : VoiceSettings.noMode)
    return modes.first { $0.id == id }
  }
}
