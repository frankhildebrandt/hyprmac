import HyprAvatarControl
import HyprIPC
import Testing

@Test func anOversizedPatchIsRejected() {
  let padding = String(repeating: " ", count: 16_384)
  #expect(throws: CommandError.self) { try ScenePatch(#"{"ambient":1}"# + padding) }
}

private func room(_ json: String, from room: Room = Room()) throws -> Room {
  try ScenePatch(json).applied(to: room)
}

@Test func aPatchKeepsEverythingItDoesNotMention() throws {
  let first = try room(##"{"ambient":0.3,"backdrop":"#102030"}"##)
  let second = try room(#"{"ambient":0.5}"#, from: first)
  #expect(second.ambient == 0.5)
  #expect(second.backdrop == "#102030")
}

@Test func aNewSpotUsesDefaultsAndALaterEditKeepsItsOtherValues() throws {
  let first = try room(#"{"spots":[{"id":"key","x":2}]}"#)
  let lamp = try #require(first.spots.first)
  #expect(lamp.x == 2 && lamp.y == 3.5 && lamp.intensity == 0.85)
  let second = try room(#"{"spots":[{"id":"key","intensity":0.2}]}"#, from: first)
  #expect(second.spots.count == 1)
  #expect(second.spots[0].x == 2 && second.spots[0].intensity == 0.2)
}

@Test func spotsCanBeReplacedInOneChange() throws {
  let full = try room(#"{"spots":[{"id":"a"},{"id":"b"},{"id":"c"}]}"#)
  let next = try room(#"{"removeSpots":["a"],"spots":[{"id":"d"}]}"#, from: full)
  #expect(next.spots.map(\.id) == ["b", "c", "d"])
}

@Test func aColorChangeSweepsByDefaultAndADurationOverridesIt() throws {
  #expect(try room(#"{"ambient":0.5}"#).duration == 1)
  #expect(try room(##"{"backdrop":"#000000"}"##).duration == 2.4)
  #expect(try room(##"{"backdrop":"#FFFFFF"}"##).duration == 1)
  #expect(try room(##"{"backdrop":"#000000","duration":0}"##).duration == 0)
}

@Test(arguments: [
  "", "[]", "{}", #"{"duration":1}"#, #"{"ambient":1.6}"#, #"{"ambient":true}"#,
  #"{"ambient":"1"}"#,
  #"{"backdrop":"red"}"#, #"{"light":"day"}"#, #"{"spots":[{"x":1}]}"#,
  #"{"spots":[{"id":"a","size":3}]}"#, #"{"spots":[{"id":"a"},{"id":"a"}]}"#,
  #"{"spots":[{"id":"a b"}]}"#, #"{"spots":[{"id":"a","angle":90}]}"#,
  #"{"spots":[{"id":"a","x":0,"y":1,"z":0,"targetX":0,"targetY":1,"targetZ":0}]}"#,
  #"{"spots":[{"id":"a"},{"id":"b"},{"id":"c"},{"id":"d"}]}"#,
  #"{"removeSpots":["missing"]}"#, #"{"duration":6,"ambient":1}"#,
])
func anInvalidPatchIsRejected(_ json: String) {
  #expect(throws: CommandError.self) { try room(json) }
}

/// Whoever corrects one fault after the other should not see them in another order each time.
@Test func ofSeveralFaultsTheSameOneIsAlwaysNamed() {
  func check(_ names: [String], _ json: (_ faults: String) -> String) {
    for start in names.indices {
      let faults = names[start...].map { #""\#($0)":-9999"# }.joined(separator: ",")
      let error = #expect(throws: CommandError.self) { try room(json(faults)) }
      let message = error?.message ?? ""
      #expect(message.contains("Expected \(names[start]) "), "\(message)")
    }
  }
  check(["ambient", "duration"]) { #"{"backdrop":7,"spots":7,\#($0)}"# }
  check(["x", "y", "z", "targetX", "targetY", "targetZ", "intensity", "angle", "beam"]) {
    #"{"spots":[{"id":"a","color":7,\#($0)}]}"#
  }
}
