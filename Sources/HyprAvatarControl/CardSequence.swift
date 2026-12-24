import HyprIPC

extension Card {
  /// Who calls whom in which order, for example for a sign-in or a payment.
  package struct Sequence: Codable, Equatable, Sendable {
    static let actorsRange = 2...6
    static let limit = 16
    static let actorLimit = 40

    package struct Message: Codable, Equatable, Sendable {
      static let textLimit = 60

      package fileprivate(set) var from: String
      package fileprivate(set) var to: String
      package let text: String
      package let reply: Bool
      package fileprivate(set) var rating: Rating?

      init(_ value: Any) throws {
        var fields = try ObjectFields(value, in: "messages")
        from = try fields.required("from", limit: Sequence.actorLimit)
        to = try fields.required("to", limit: Sequence.actorLimit)
        text = try fields.required("text", limit: Self.textLimit)
        reply = try fields.flag("reply")
        rating = try fields.choice("rating")
        try fields.finish()
      }
    }

    package let actors: [String]
    package private(set) var messages: [Message]

    /// A text is a sequence diagram of Mermaid.
    init(_ value: Any) throws {
      let value = try (value as? String).map(MermaidSequence.fields) ?? value
      var fields = try ObjectFields(value, in: "sequence")
      actors = try Card.list("actors", Self.actorsRange, fields.take("actors") ?? [], Self.actor)
      messages = try Card.list(
        "messages", 1...Self.limit, fields.take("messages") ?? [], Message.init)
      try fields.finish()
      try check()
      for index in messages.indices {
        messages[index].from = known(messages[index].from)
        messages[index].to = known(messages[index].to)
      }
    }

    /// The spelling of actors. The page compares names letter by letter.
    private func known(_ name: String) -> String { actors.first { $0 == name } ?? name }

    private static func actor(_ value: Any) throws -> String {
      guard let name = value as? String, 1...actorLimit ~= name.count else {
        throw CommandError("Expected actors as texts of 1 to \(actorLimit) characters")
      }
      return name
    }

    private func check() throws {
      var known: Set<String> = []
      for actor in actors where !known.insert(actor).inserted {
        throw CommandError("In sequence two actors are called \(actor)")
      }
      if let name = messages.flatMap({ [$0.from, $0.to] }).first(where: { !known.contains($0) }) {
        let names = actors.joined(separator: ", ")
        throw CommandError("Unknown actor \(name) in messages. Expected one of \(names)")
      }
    }

    /// Ratings change while the sequence is visible, for example when a step fails.
    var withoutLiveParts: Self {
      var sequence = self
      for index in messages.indices { sequence.messages[index].rating = nil }
      return sequence
    }

    static var schema: HyprIPC.Message {
      let message = object(
        [
          "from": Card.text(actorLimit, "One of actors"),
          "to": Card.text(actorLimit, "One of actors, also the same for a step of its own"),
          "text": Card.text(Message.textLimit, "Such as Fetch the token"),
          "reply": ["type": "boolean", "description": "An answer, with a dashed line"],
          "rating": rating,
        ], ["from", "to", "text"])
      let fields = object(
        [
          "actors": list(
            actorsRange, Card.text(actorLimit), "From left to right, such as App, API, Database"),
          "messages": list(1...limit, message, "In their order. The stage numbers them."),
        ], ["actors", "messages"])
      return [
        "anyOf": [
          fields,
          [
            "type": "string",
            "description":
              "A diagram of Mermaid, beginning with sequenceDiagram. Its notes, loops and groups are ignored.",
          ],
        ],
        "description":
          "Who calls whom in which order, such as a sign-in or a payment. Use flow for structures without an order. Raise shown to explain one message after the other.",
      ]
    }
  }
}
