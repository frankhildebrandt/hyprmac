import HyprAvatarControl
import HyprIPC
import Testing

private func card(_ json: String) throws -> Card {
  let patch = try DisplayPatch(#"{"card":\#(json)}"#)
  return try #require(try patch.applied(to: nil, sources: [], side: .right).card)
}

@Test func everyPeriodOfATimelineIsAnEntry() throws {
  let plan = try card(
    #"{"timeline":{"today":"2026-03-10","entries":[{"text":"Plan","from":"2026-01-12","to":"2026-02","state":"done","note":"5 weeks"},{"text":"Launch","from":"2026"}]}}"#
  )
  #expect(plan.entries == 2 && plan.timeline?.today == "2026-03-10")
  #expect(plan.timeline?.entries.first?.state == .done)
  #expect(plan.timeline?.entries.last?.to == nil && plan.timeline?.entries.last?.state == nil)
}

/// A plan moves while the audience looks at it. Its card must stay, so that the bars glide.
@Test func aTimelineStaysTheSameWhileItsDatesAndStatesChange() throws {
  let before = try card(
    #"{"timeline":{"today":"2026-03-10","entries":[{"text":"Move","from":"2026-03","to":"2026-04"}]}}"#
  )
  let after = try card(
    #"{"timeline":{"today":"2026-03-11","entries":[{"text":"Move","from":"2026-04","to":"2026-06-02","state":"failed","note":"late"}]}}"#
  )
  let event = try card(
    #"{"timeline":{"today":"2026-03-10","entries":[{"text":"Move","from":"2026-03"}]}}"#)
  #expect(before.source == after.source)
  #expect(before.source != event.source)
}

@Test func aPeriodMayEndInTheMonthOfItsBeginning() throws {
  #expect(
    throws: Never.self,
    performing: {
      try card(
        #"{"timeline":{"entries":[{"text":"a","from":"2026-03-14","to":"2026-03"},{"text":"b","from":"2024-02-29","to":"2024-02-29"}]}}"#
      )
    })
}

@Test(arguments: [
  (#"{"timeline":{"entries":[]}}"#, "entries as a list of 1 to 10"),
  (#"{"timeline":{"entries":[{"text":"a"}]}}"#, "from of entries"),
  (#"{"timeline":{"entries":[{"text":"a","from":"14.03.2026"}]}}"#, "2026-03-14"),
  (#"{"timeline":{"entries":[{"text":"a","from":"2026-02-30"}]}}"#, "2026-02-30"),
  (#"{"timeline":{"entries":[{"text":"a","from":"2026-13"}]}}"#, "2026-13"),
  (#"{"timeline":{"entries":[{"text":"a","from":"2026-03","to":"2026-02-27"}]}}"#, "a ends before"),
  (#"{"timeline":{"entries":[{"text":"a","from":"2026","state":"late"}]}}"#, "open, active"),
  (#"{"timeline":{"entries":[{"text":"a","from":"2026"}],"today":"now"}}"#, "today"),
  (#"{"timeline":{"entries":[{"text":"a","from":"2026"}]},"items":["b"]}"#, "only one of"),
])
func aFaultyTimelineNamesItsFault(_ json: String, _ reason: String) {
  let error = #expect(throws: CommandError.self) { try card(json) }
  #expect(error?.message.contains(reason) == true, "\(error?.message ?? "")")
}
