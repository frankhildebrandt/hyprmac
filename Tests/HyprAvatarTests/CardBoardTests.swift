import HyprAvatarControl
import HyprIPC
import Testing

private func card(_ json: String) throws -> Card {
  let patch = try DisplayPatch(#"{"card":\#(json)}"#)
  return try #require(try patch.applied(to: nil, sources: [], side: .right).card)
}

@Test func everyTaskOnABoardIsAnEntry() throws {
  let board = try card(
    #"{"board":{"lanes":["You","CI"],"entries":[{"text":"PR 564","lane":"CI","note":"Mac build","rating":"warning"},{"text":"PR 569","lane":"You"},{"text":"PR 566","lane":"You"}]}}"#
  )
  #expect(board.entries == 3)
  #expect(board.board?.entries.map(\.lane) == ["CI", "You", "You"])
}

/// A task moves on while the audience looks at the board.
@Test func aBoardStaysTheSameWhileItsTasksMove() throws {
  let before = try card(
    #"{"board":{"lanes":["You","CI"],"entries":[{"text":"PR 564","lane":"CI","note":"Mac build"}]}}"#
  )
  let after = try card(
    #"{"board":{"lanes":["You","CI"],"entries":[{"text":"PR 564","lane":"You","rating":"good"}]}}"#)
  let other = try card(
    #"{"board":{"lanes":["You","Review"],"entries":[{"text":"PR 564","lane":"You"}]}}"#)
  #expect(before.source == after.source)
  #expect(before.source != other.source)
}

@Test(arguments: [
  (#"{"board":{"lanes":["a"],"entries":[{"text":"b","lane":"a"}]}}"#, "lanes as a list of 2 to 5"),
  (#"{"board":{"lanes":["a","a"],"entries":[{"text":"b","lane":"a"}]}}"#, "two lanes are called a"),
  (#"{"board":{"lanes":["a",7],"entries":[{"text":"b","lane":"a"}]}}"#, "lanes"),
  (#"{"board":{"lanes":["a","b"]}}"#, "entries as a list of 1 to 12"),
  (#"{"board":{"lanes":["a","b"],"entries":[{"text":"c"}]}}"#, "lane of entries"),
  (
    #"{"board":{"lanes":["a","b"],"entries":[{"text":"c","lane":"d"}]}}"#,
    "Unknown lane d. Expected one of a, b"
  ),
  (
    #"{"board":{"lanes":["a","b"],"entries":[{"text":"c","lane":"a"}]},"items":["d"]}"#,
    "only one of"
  ),
])
func aFaultyBoardNamesItsFault(_ json: String, _ reason: String) {
  let error = #expect(throws: CommandError.self) { try card(json) }
  #expect(error?.message.contains(reason) == true, "\(error?.message ?? "")")
}
