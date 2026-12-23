import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private func manifest(_ id: String, _ kind: String) -> String {
  #"""
  {"format":1,"id":"\#(id)","name":"\#(id)","kind":"\#(kind)","main":"main.js","prompt":"A \#(id)",
   "functions":{"glow":{"description":"Glow","parameters":{
     "level":{"type":"integer","minimum":0,"maximum":9,"default":2},
     "on":{"type":"boolean","default":false}}},"blink":{"description":"Blink once"}}}
  """#
}

@MainActor private func withFunctions(_ check: (RuntimeFixture) throws -> Void) throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  for (id, kind) in [("lamp", "prop"), ("robot", "avatar"), ("gallery", "room")] {
    let folder = try fixture.addon(id, kind, files: ["addon.json": manifest(id, kind)])
    try fixture.runtime.execute(["avatar.addon.install", folder])
    fixture.questions.removeFirst().answer(true)
  }
  try check(fixture)
}

@MainActor @Test func onlyWhatIsOnTheStageOffersItsFunctions() throws {
  try withFunctions { fixture in
    #expect(fixture.runtime.actions?.functions.isEmpty == true)
    try fixture.runtime.execute(["avatar.prop.set", #"{"id":"left","addon":"lamp"}"#])
    try fixture.runtime.execute(["avatar.use", "robot"])
    try fixture.runtime.execute(["avatar.use", "gallery"])
    let functions = try #require(fixture.runtime.actions?.functions)
    #expect(functions.map(\.owner) == ["robot", "gallery", "lamp (left)"].flatMap { [$0, $0] })
    #expect(functions.map(\.name) == ["blink", "glow", "blink", "glow", "blink", "glow"])
  }
}

@MainActor @Test func aFunctionStartsWithItsLastValuesAndTakesNewOnes() throws {
  try withFunctions { fixture in
    try fixture.runtime.execute(["avatar.prop.set", #"{"id":"lamp"}"#])
    try fixture.runtime.execute(["avatar.prop.call", "lamp", "glow", #"{"level":7}"#])
    let glow = try #require(fixture.runtime.actions?.functions.last)
    #expect(glow.values == ["level": .number(7), "on": .bool(false)])
    try fixture.runtime.execute(glow.command(["on": .bool(true)]))
    let next = try #require(fixture.runtime.actions?.functions.last)
    #expect(next.values == ["level": .number(7), "on": .bool(true)])
  }
}

@MainActor @Test func figuresAndRoomsAreCalledByTheirAddon() throws {
  try withFunctions { fixture in
    try fixture.runtime.execute(["avatar.use", "robot"])
    let blink = try #require(fixture.runtime.actions?.functions.first)
    #expect(try blink.command([:]) == ["avatar.addon.call", "robot", "blink", "{}"])
  }
}
