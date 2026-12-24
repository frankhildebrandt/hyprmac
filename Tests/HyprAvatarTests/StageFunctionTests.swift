import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private func manifest(_ id: String, _ kind: String) -> String {
  #"""
  {"format":1,"id":"\#(id)","name":"\#(id)","kind":"\#(kind)","main":"main.js","prompt":"A \#(id)",
   "functions":{"glow":{"description":"Glow","parameters":{
     "level":{"type":"integer","minimum":0,"maximum":9,"default":2},
     "on":{"type":"boolean","default":false}}}}}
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
    #expect(fixture.runtime.actions?.specials.isEmpty == true)
    try fixture.runtime.execute(["avatar.prop.set", #"{"id":"left","addon":"lamp"}"#])
    try fixture.runtime.execute(["avatar.use", "robot"])
    try fixture.runtime.execute(["avatar.use", "gallery"])
    let specials = try #require(fixture.runtime.actions?.specials)
    #expect(specials.map(\.owner) == ["robot", "gallery", "lamp (left)"])
    #expect(specials.flatMap(\.forms).map(\.name) == ["glow", "glow", "glow"])
  }
}

@MainActor @Test func aFunctionStartsWithItsLastValuesAndTakesNewOnes() throws {
  try withFunctions { fixture in
    try fixture.runtime.execute(["avatar.prop.set", #"{"id":"lamp"}"#])
    try fixture.runtime.execute(["avatar.prop.call", "lamp", "glow", #"{"level":7}"#])
    @MainActor func glow() throws -> StageFunction {
      try #require(fixture.runtime.actions?.specials.first?.forms.first)
    }
    let last = try glow()
    #expect(last.values == ["level": .number(7), "on": .bool(false)])
    try fixture.runtime.execute(last.command(["on": .bool(true)]))
    let next = try glow()
    #expect(next.values == ["level": .number(7), "on": .bool(true)])
  }
}
