import HyprAvatarControl
import HyprIPC
import Testing

private func card(_ json: String) throws -> Card {
  let patch = try DisplayPatch(#"{"card":\#(json)}"#)
  return try #require(try patch.applied(to: nil, source: nil, side: .right).card)
}

@Test func everyTileStepAndColumnIsAnEntry() throws {
  let tiles = try card(
    #"{"tiles":[{"label":"Users","value":12,"trend":-2,"rating":"good","history":[1,2]},{"label":"Errors","value":0,"unit":"%"}]}"#
  )
  #expect(tiles.entries == 2 && tiles.tiles?.first?.rating == .good)
  let steps = try card(#"{"steps":[{"text":"Build","state":"done"},{"text":"Test"}]}"#)
  #expect(steps.entries == 2 && steps.steps?.map(\.state) == [.done, .open])
  let columns = try card(#"{"columns":[{"title":"Before","items":["a"]},{"items":["b","c"]}]}"#)
  #expect(columns.entries == 2)
}

@Test func aPointCanHaveItsOwnRating() throws {
  let columns = try card(
    #"{"columns":[{"rating":"good","items":["Fast",{"text":"Costly","rating":"warning"}]},{"items":[{"text":"Slow"}]}]}"#
  ).columns
  #expect(columns?.first?.items.map(\.text) == ["Fast", "Costly"])
  #expect(columns?.first?.items.map(\.rating) == [.good, .warning])
  #expect(columns?.last?.items.map(\.rating) == [nil])
}

/// A status board changes all the time. Its card must stay, so that the changes glide.
@Test(arguments: [
  (
    #"{"title":"a","text":"12:04","tiles":[{"label":"b","value":1,"trend":1,"history":[1,2]}]}"#,
    #"{"title":"a","text":"12:05","tiles":[{"label":"b","value":2,"rating":"bad","history":[1,2,3]}]}"#
  ),
  (
    #"{"steps":[{"text":"a","state":"active"},{"text":"b"}]}"#,
    #"{"steps":[{"text":"a","state":"done","note":"3 s"},{"text":"b","state":"active"}]}"#
  ),
  (#"{"number":{"value":1},"text":"12:04"}"#, #"{"number":{"value":2},"text":"12:05"}"#),
])
func aStatusCardStaysTheSameWhileItsValuesChange(_ before: String, _ after: String) throws {
  #expect(try card(before).source == card(after).source)
}

@Test func otherWordsMakeAnotherCard() throws {
  #expect(
    try card(#"{"steps":[{"text":"a"}]}"#).source != card(#"{"steps":[{"text":"b"}]}"#).source)
  #expect(try card(#"{"text":"a"}"#).source != card(#"{"text":"b"}"#).source)
}

@Test(arguments: [
  (#"{"tiles":[]}"#, "tiles"), (#"{"tiles":[{"label":"a"}]}"#, "value of tiles"),
  (#"{"tiles":[{"value":1}]}"#, "label of tiles"),
  (#"{"tiles":[{"label":"a","value":1,"rating":"great"}]}"#, "good, warning, bad"),
  (#"{"tiles":[{"label":"a","value":1,"history":[1]}]}"#, "history"),
  (#"{"steps":[{"state":"done"}]}"#, "text of steps"),
  (#"{"steps":[{"text":"a","state":"half"}]}"#, "open, active, done, failed"),
  (#"{"columns":[{"items":["a"]}]}"#, "columns"),
  (#"{"columns":[{"items":["a"]},{"title":"b","items":[]}]}"#, "items"),
  (#"{"columns":[{"items":["a"]},{"items":[7]}]}"#, "items"),
  (
    #"{"columns":[{"items":["a"]},{"items":[{"text":"b","rating":"fine"}]}]}"#, "good, warning, bad"
  ),
  (#"{"tiles":[{"label":"a","value":1}],"steps":[{"text":"a"}]}"#, "only one of"),
])
func faultyStatusCardsNameTheirFault(_ json: String, _ reason: String) {
  let error = #expect(throws: CommandError.self) { try card(json) }
  #expect(error?.message.contains(reason) == true, "\(error?.message ?? "")")
}
