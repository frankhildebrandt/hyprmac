import HyprAvatarControl
import HyprIPC
import Testing

private func card(_ json: String) throws -> Card {
  let patch = try DisplayPatch(#"{"card":\#(json)}"#)
  return try #require(try patch.applied(to: nil, sources: [], side: .right).card)
}

@Test func everyRowOfAMatrixIsAnEntry() throws {
  let matrix = try card(
    #"{"matrix":{"columns":["Tests","Lab"],"rows":[{"text":"Token","cells":["yes","open"]},{"text":"Networks","cells":["partial"]}]}}"#
  )
  #expect(matrix.entries == 2)
  #expect(matrix.matrix?.rows.map(\.cells) == [[.yes, .open], [.partial, Card.Matrix.Cell.none]])
}

/// One check after the other turns out well while the audience looks at the matrix.
@Test func aMatrixStaysTheSameWhileItsCellsChange() throws {
  let before = try card(
    #"{"matrix":{"columns":["Tests"],"rows":[{"text":"Token","cells":["open"]}]}}"#)
  let after = try card(
    #"{"matrix":{"columns":["Tests"],"rows":[{"text":"Token","cells":["yes"]}]}}"#)
  let other = try card(#"{"matrix":{"columns":["Lab"],"rows":[{"text":"Token","cells":["yes"]}]}}"#)
  #expect(before.source == after.source)
  #expect(before.source != other.source)
}

@Test(arguments: [
  (#"{"matrix":{"rows":[{"text":"a","cells":["yes"]}]}}"#, "columns of matrix as a list of 1 to 8"),
  (#"{"matrix":{"columns":["a"],"rows":[]}}"#, "rows as a list of 1 to 16"),
  (#"{"matrix":{"columns":["a"],"rows":[{"text":"b"}]}}"#, "cells"),
  (
    #"{"matrix":{"columns":["a"],"rows":[{"text":"b","cells":["maybe"]}]}}"#,
    "yes, partial, no, open, none"
  ),
  (
    #"{"matrix":{"columns":["a"],"rows":[{"text":"b","cells":["yes","no"]}]}}"#,
    "b has more cells than there are columns"
  ),
  (
    #"{"matrix":{"columns":["a"],"rows":[{"text":"b","cells":["yes"]}]},"items":["c"]}"#,
    "only one of"
  ),
])
func aFaultyMatrixNamesItsFault(_ json: String, _ reason: String) {
  let error = #expect(throws: CommandError.self) { try card(json) }
  #expect(error?.message.contains(reason) == true, "\(error?.message ?? "")")
}
