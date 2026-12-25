import HyprIPC

/// A voice in an account of the user, described in words and saved in ChatGPT or collected at ElevenLabs.
package struct OwnVoice: Codable, Equatable, Sendable {
  package let id: String
  /// ChatGPT has none.
  package let name: String?
  package let description: String

  package init(id: String, name: String? = nil, description: String) {
    (self.id, self.name, self.description) = (id, name, description)
  }

  package var message: Message {
    var message = ["voice": id, "description": description]
    message["name"] = name
    return message
  }

  /// The name, or the first words of the description.
  package var title: String {
    let title = name ?? description
    return title.count > 60 ? title.prefix(59) + "…" : title
  }
}

/// What a new voice sounds like.
package struct VoicePlan: Equatable, Sendable {
  package let description: String
  private let sample: String

  private static let limit = 2000

  package init(_ json: String) throws {
    var fields = try ObjectFields(ObjectFields.decode(json), in: "voice")
    description = try Self.text(fields.take("description"), "description")
    sample = try Self.text(fields.take("sample"), "sample")
    try fields.finish()
  }

  /// The arguments for OpenAI Sound.
  package var order: Message { ["description": description, "script_hint": sample] }

  private static func text(_ value: Any?, _ name: String) throws -> String {
    guard let text = value as? String, text.count <= limit, !text.allSatisfy(\.isWhitespace) else {
      throw CommandError("Expected \(name) as a text of up to \(limit) characters")
    }
    return text
  }

  static var schema: Message {
    var schema = ScenePatch.object([
      "description": [
        "type": "string", "maxLength": limit,
        "description":
          "A fictional voice in a few sentences: age, timbre, accent, pace and temperament. Name the language it speaks. Never describe a real person.",
      ],
      "sample": [
        "type": "string", "maxLength": limit,
        "description":
          "Words that this voice would say, in its language and for 8 to 12 seconds, about 25 to 30 words. It must not be shorter than 6 seconds.",
      ],
    ])
    schema["required"] = ["description", "sample"]
    return schema
  }
}
