import HyprAvatarControl
import HyprIPC
import Testing

private func card(_ json: String) throws -> Card {
  let patch = try DisplayPatch(#"{"card":\#(json)}"#)
  return try #require(try patch.applied(to: nil, sources: [], side: .right).card)
}

@Test func everyMeasurementIsAnEntry() throws {
  let changes = try card(
    #"{"changes":[{"text":"Dashboard","before":1520,"after":200,"unit":"ms","goal":250,"better":"lower"},{"text":"Hits","before":3,"after":4}]}"#
  )
  #expect(changes.entries == 2)
  #expect(changes.changes?.first?.better == .lower && changes.changes?.last?.better == nil)
}

/// New measurements come in while the audience looks at them.
@Test func aCardOfChangesStaysTheSameWhileItsNumbersChange() throws {
  let before = try card(#"{"changes":[{"text":"Dashboard","before":1520,"after":900,"goal":250}]}"#)
  let after = try card(#"{"changes":[{"text":"Dashboard","before":1500,"after":200,"goal":200}]}"#)
  let other = try card(#"{"changes":[{"text":"Dashboard","before":1520,"after":900}]}"#)
  #expect(before.source == after.source)
  #expect(before.source != other.source)
}

@Test(arguments: [
  (#"{"changes":[]}"#, "changes as a list of 1 to 6"),
  (#"{"changes":[{"text":"a","before":1}]}"#, "after"),
  (#"{"changes":[{"text":"a","before":-1,"after":2}]}"#, "before from 0"),
  (#"{"changes":[{"text":"a","before":1,"after":2,"better":"less"}]}"#, "lower, higher"),
  (#"{"changes":[{"text":"a","before":1,"after":2}],"items":["c"]}"#, "only one of"),
])
func aFaultyChangeNamesItsFault(_ json: String, _ reason: String) {
  let error = #expect(throws: CommandError.self) { try card(json) }
  #expect(error?.message.contains(reason) == true, "\(error?.message ?? "")")
}
