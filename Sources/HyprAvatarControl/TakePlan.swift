import Foundation
import HyprIPC

/// The wish to turn the recording of a person into a figure.
package struct TakePlan: Equatable, Sendable {
  package let file: String
  /// An earlier recording with this ID is replaced. Without an ID the file gives the figure a new one.
  package let id: String?
  package let name: String
  /// The spoken language with its region, such as de-DE.
  package let language: String?

  private static let nameLimit = 60

  package init(_ json: String) throws {
    var fields = try ObjectFields(ObjectFields.decode(json, "the recording"), in: "take")
    guard let file = try fields.path("file", of: "the movie") else {
      throw CommandError("Expected file as the absolute path of a movie")
    }
    self.file = file
    id = try fields.text("id", limit: 48)
    if let id { try Self.check(id) }
    let title = URL(filePath: file).deletingPathExtension().lastPathComponent
    name = try fields.text("name", limit: Self.nameLimit) ?? String(title.prefix(Self.nameLimit))
    guard ScenePatch.matches(name, "^[^\\p{Cc}]+$") else {
      throw CommandError("Expected name of take without line breaks")
    }
    language = try fields.text("language", limit: 6)
    guard language.map({ ScenePatch.matches($0, Voice.languagePattern) }) != false else {
      throw CommandError("Expected language of take with its region, such as de-DE")
    }
    try fields.finish()
  }

  private static func check(_ id: String) throws {
    guard ScenePatch.matches(id, AddonManifest.idPattern) else {
      throw CommandError("Expected id of take with lowercase letters, digits and -")
    }
    guard !AddonManifest.builtIn.contains(id) else {
      throw CommandError("The id \(id) is reserved")
    }
  }

  /// The chosen ID, or one from the name of the file that nobody uses yet.
  package func id(avoiding taken: Set<String>) -> String {
    if let id { return id }
    let title = URL(filePath: file).deletingPathExtension().lastPathComponent
    let latin = title.applyingTransform(.toLatin, reverse: false) ?? title
    let words = latin.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
      .split { !$0.isASCII || !($0.isLetter || $0.isNumber) }
    let base = words.isEmpty ? "recording" : String(words.joined(separator: "-").prefix(40))
    let used = taken.union(AddonManifest.builtIn)
    let further = (2...).lazy.map { "\(base)-\($0)" }
    return used.contains(base) ? further.first { !used.contains($0) } ?? base : base
  }
}

extension TakePlan {
  static var schema: Message {
    var schema = ScenePatch.object([
      "file": [
        "type": "string", "pattern": "^/",
        "description": "Absolute path of a movie that shows one person, up to five minutes long",
      ],
      "id": [
        "type": "string", "pattern": AddonManifest.idPattern,
        "description":
          "The ID of the new figure. An earlier recording with this ID is replaced. By default it follows from the name of the file.",
      ],
      "name": [
        "type": "string", "minLength": 1, "maxLength": nameLimit,
        "description": "The name in the menu, by default that of the file",
      ],
      "language": [
        "type": "string", "pattern": Voice.languagePattern,
        "description":
          "The language that the person speaks, such as de-DE. By default it is that of the voice of the figure on the stage. avatar_take_transcript tells which one was used.",
      ],
    ])
    schema["required"] = ["file"]
    return schema
  }
}
