import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private let sales =
  #"{"title":"Sales","chart":{"kind":"bars","values":[{"label":"Q1","value":2},{"label":"Q2","value":4}]}}"#

private func display(_ changes: String..., from start: Display? = nil) throws -> Display {
  var display = start
  for change in changes {
    display = try DisplayPatch(change).applied(to: display, sources: [], side: .right)
  }
  return try #require(display)
}

@Test func aCardWithOtherValuesStaysTheSameSlide() throws {
  let first = try display(#"{"card":\#(sales),"zoom":1.5}"#, #"{"focus":2}"#)
  #expect(first.card?.chart?.values.map(\.value) == [2, 4] && first.focus == 2)
  let live = sales.replacing(#""value":4"#, with: #""value":9"#)
  let next = try display(#"{"card":\#(live)}"#, from: first)
  #expect(next.source == first.source && next.focus == 2 && next.zoom == 1.5)
  #expect(next.card?.chart?.values.map(\.value) == [2, 9])
  let other = try display(#"{"card":{"title":"Team"}}"#, from: next)
  #expect(other.source != first.source && other.focus == nil && other.zoom == 1)
}

@Test func theFigurePointsEitherAtAnEntryOrAtAPlace() throws {
  let card = #"{"card":{"items":["a","b","c"]},"shown":1}"#
  let entry = try display(card, #"{"point":{"x":0.1,"y":0.1}}"#, #"{"focus":1,"shown":2}"#)
  #expect(entry.focus == 1 && entry.point == nil && entry.shown == 2)
  let place = try display(#"{"point":{"x":0.1,"y":0.1}}"#, from: entry)
  #expect(place.focus == nil && place.point != nil)
  #expect(try display(#"{"focus":0}"#, from: entry).focus == nil)
}

@Test(arguments: [
  (#"{"card":{}}"#, "at least"), (#"{"card":7}"#, "object"),
  (#"{"card":{"titel":"x"}}"#, "titel"),
  (#"{"card":{"items":["a"],"number":{"value":1}}}"#, "only one of"),
  (#"{"card":{"items":[]}}"#, "items"), (#"{"card":{"number":{"value":"1"}}}"#, "value of number"),
  (#"{"card":{"chart":{"kind":"pie","values":[]}}}"#, "bars, line, ring"),
  (#"{"card":{"chart":{"kind":"ring","values":[{"label":"a","value":-1}]}}}"#, "ring"),
  (#"{"card":{"chart":{"kind":"bars","values":[{"name":"a","value":1}]}}}"#, "name"),
  (#"{"card":{"title":"a","accent":"red"}}"#, "accent"),
  (#"{"card":{"title":"a"},"file":"/a.png"}"#, "either"), (#"{"focus":1.5}"#, "focus"),
])
func aFaultyCardNamesItsFault(_ json: String, _ reason: String) {
  let error = #expect(throws: CommandError.self) {
    try AvatarCommand.validated(["avatar.display.set", json])
  }
  #expect(error?.message.contains(reason) == true, "\(error?.message ?? "")")
}

@Test func anEntryThatDoesNotExistCannotBeChosen() throws {
  for change in [#"{"focus":3}"#, #"{"shown":3}"#] {
    let error = #expect(throws: CommandError.self) {
      try display(#"{"card":\#(sales)}"#, change)
    }
    #expect(error?.message.contains("0 to 2") == true)
  }
}

@MainActor @Test func aCardIsBackAfterARestart() throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  try fixture.runtime.execute(["avatar.display.set", #"{"card":\#(sales),"focus":1}"#])
  let before = fixture.shown.last?.display
  fixture.restart()
  try fixture.runtime.start()
  #expect(before != nil && fixture.shown.last?.display == before)
}
