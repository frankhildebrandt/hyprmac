import HyprAvatarControl
import HyprIPC
import Testing

private func card(_ json: String) throws -> Card {
  let patch = try DisplayPatch(#"{"card":\#(json)}"#)
  return try #require(try patch.applied(to: nil, sources: [], side: .right).card)
}

@Test func everyDecisionIsAnEntry() throws {
  let open = try card(
    #"{"decisions":[{"text":"Merge #564?","proposal":"Yes","note":"Then #566 can begin"},{"text":"Which name?"}]}"#
  )
  #expect(open.entries == 2)
  #expect(open.decisions?.first?.proposal == "Yes" && open.decisions?.last?.answer == nil)
}

/// The answers come one after the other while the questions are visible.
@Test func aCardOfDecisionsStaysTheSameWhileTheAnswersArrive() throws {
  let open = try card(#"{"decisions":[{"text":"Merge?","proposal":"Yes"}]}"#)
  let answered = try card(
    #"{"decisions":[{"text":"Merge?","proposal":"Yes","answer":"Not yet"}]}"#)
  let other = try card(#"{"decisions":[{"text":"Merge?","proposal":"No"}]}"#)
  #expect(open.source == answered.source)
  #expect(open.source != other.source)
}

@Test(arguments: [
  (#"{"decisions":[]}"#, "decisions as a list of 1 to 5"),
  (#"{"decisions":[{"proposal":"Yes"}]}"#, "text of decisions"),
  (#"{"decisions":[{"text":"a","answer":""}]}"#, "answer of decisions"),
  (#"{"decisions":[{"text":"a","state":"open"}]}"#, "Unknown field state in decisions"),
  (#"{"decisions":[{"text":"a"}],"items":["b"]}"#, "only one of"),
])
func aFaultyDecisionNamesItsFault(_ json: String, _ reason: String) {
  let error = #expect(throws: CommandError.self) { try card(json) }
  #expect(error?.message.contains(reason) == true, "\(error?.message ?? "")")
}
