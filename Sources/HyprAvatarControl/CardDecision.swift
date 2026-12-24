import HyprIPC

extension Card {
  /// A question that somebody has to answer, with a proposal.
  package struct Decision: Codable, Equatable, Sendable {
    static let limit = 5
    static let textLimit = 120
    static let replyLimit = 60

    package let text: String
    package let proposal: String?
    /// What follows from the proposal.
    package let note: String?
    package internal(set) var answer: String?

    init(_ value: Any) throws {
      var fields = try ObjectFields(value, in: "decisions")
      text = try fields.required("text", limit: Self.textLimit)
      proposal = try fields.text("proposal", limit: Self.replyLimit)
      note = try fields.text("note", limit: Self.textLimit)
      answer = try fields.text("answer", limit: Self.replyLimit)
      try fields.finish()
    }

    static var schema: Message {
      let decision = object(
        [
          "text": Card.text(textLimit, "A question that can be answered in a few words"),
          "proposal": Card.text(replyLimit, "What you recommend, such as Yes, today"),
          "note": Card.text(textLimit, "What follows from the proposal, or why"),
          "answer": Card.text(replyLimit, "The decision. It takes the place of the proposal."),
        ], ["text"])
      return list(
        1...limit, decision,
        "Open decisions, numbered so that the user can answer by number. Send the card again with an answer as soon as one is made."
      )
    }
  }
}
