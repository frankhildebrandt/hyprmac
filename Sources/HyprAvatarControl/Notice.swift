import HyprIPC

/// A message that floats in front of the stage for a while.
package struct Notice: Codable, Equatable, Sendable {
  package enum Kind: String, CaseIterable, Codable, Sendable {
    case info, success, warning, error, reminder, message
  }

  package static let limit = 4
  static let titleLimit = 120
  package static let textLimit = 240

  package let id: String
  package let title: String
  package let text: String?
  package let kind: Kind
  package let progress: Double?
  /// How long the notice stays. 0 keeps it until it is removed.
  package let seconds: Double
  /// A new number begins the time again, even if everything else stays.
  package let serial: Int

  fileprivate var isRunning: Bool { Self.isRunning(progress) }
  fileprivate static func isRunning(_ progress: Double?) -> Bool {
    progress.map { $0 < 1 } ?? false
  }
}

/// A new notice or a change to a visible one. Omitted fields stay as they are.
package struct NoticePatch {
  package let id: String?
  private let title: String?
  private let text: String?
  private let kind: Notice.Kind?
  private let progress: Double?
  private let seconds: Double?

  static let seconds = 0.0...3600

  package init(_ json: String) throws {
    var fields = try ObjectFields(ObjectFields.decode(json), in: "notice")
    id = try fields.text("id", limit: 48)
    title = try fields.text("title", limit: Notice.titleLimit)
    text = try fields.text("text", limit: Notice.textLimit)
    kind = try fields.choice("kind")
    progress = try fields.optionalNumber("progress", in: 0...1)
    seconds = try fields.optionalNumber("seconds", in: Self.seconds)
    try fields.finish()
    guard id.map({ ScenePatch.matches($0, ScenePatch.idPattern) }) ?? true else {
      throw CommandError("Expected an ID of letters, digits, _ or -")
    }
    guard id != nil || title != nil else { throw CommandError("A new notice needs a title") }
  }

  /// A notice with progress stays by itself until it is complete.
  package func applied(to notice: Notice?, id: String, serial: Int) throws -> Notice {
    guard let title = title ?? notice?.title else {
      throw CommandError("There is no notice \(id). A new one needs a title.")
    }
    let progress = progress ?? notice?.progress
    let isRunning = Notice.isRunning(progress)
    let lasting = notice.flatMap { $0.isRunning && $0.seconds == 0 ? nil : $0.seconds }
    let usual = isRunning ? 0 : lasting ?? 8
    return Notice(
      id: id, title: title, text: text ?? notice?.text, kind: kind ?? notice?.kind ?? .info,
      progress: progress, seconds: seconds ?? usual, serial: serial)
  }
}

extension NoticePatch {
  static var schema: Message {
    func text(_ limit: Int, _ description: String) -> Message {
      ["type": "string", "minLength": 1, "maxLength": limit, "description": description]
    }
    var schema = ScenePatch.object([
      "id": [
        "type": "string", "pattern": ScenePatch.idPattern,
        "description": "Use the same ID again to update a visible notice.",
      ],
      "title": text(Notice.titleLimit, "A few words"),
      "text": text(Notice.textLimit, "One or two short lines"),
      "kind": ["type": "string", "enum": Notice.Kind.allCases.map(\.rawValue)],
      "progress": [
        "type": "number", "minimum": 0, "maximum": 1,
        "description": "Shows a bar. The notice stays until it reaches 1.",
      ],
      "seconds": [
        "type": "number", "minimum": seconds.lowerBound, "maximum": seconds.upperBound,
        "description": "8 by default. 0 keeps the notice until it is removed.",
      ],
    ])
    schema["description"] = "A new notice needs a title. Omitted values of a visible one stay."
    return schema
  }
}
