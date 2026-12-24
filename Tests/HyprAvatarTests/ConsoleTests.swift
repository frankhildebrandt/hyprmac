import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

@MainActor private func withStage(_ check: (RuntimeFixture) throws -> Void) throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  try check(fixture)
}

@MainActor @Test func theConsoleOpensAndClosesByCommand() throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  let runtime = fixture.runtime
  try runtime.start()
  #expect(!runtime.isConsoleOpen)
  #expect(try runtime.execute(["avatar.console", "on"])["on"] as? Bool == true)
  #expect(runtime.isConsoleOpen && fixture.actions == [.console])
  #expect(try runtime.execute(["avatar.status"])["console"] as? Bool == true)
  #expect(runtime.actions?.console.isOn == true)
  #expect(try runtime.execute(["avatar.console", "toggle"])["on"] as? Bool == false)
  #expect(!runtime.isConsoleOpen && fixture.actions == [.console, .console])
}

/// Somebody may look for a window that is open behind others.
@MainActor @Test func anOpenConsoleComesToTheFrontAgain() throws {
  try withStage { fixture in
    try fixture.runtime.execute(["avatar.console", "on"])
    try fixture.runtime.execute(["avatar.console", "on"])
    #expect(fixture.runtime.isConsoleOpen && fixture.actions == [.console, .console])
  }
}

@MainActor @Test func theStageDoesNotKnowTheConsole() throws {
  try withStage { fixture in
    let shown = fixture.shown.count
    try fixture.runtime.execute(["avatar.console", "on"])
    #expect(fixture.shown.count == shown)
  }
}

@MainActor @Test func theConsoleNamesTheReasonOfAFailure() throws {
  try withStage { fixture in
    let console = Console { fixture.runtime.run($0, failed: $1) }
    console.send(["avatar.prop.remove", "lamp"])
    #expect(console.problem?.contains("There is no prop lamp") == true)
    console.send(["avatar.gesture", "wave"])
    #expect(console.problem == nil)
  }
}

@MainActor @Test func theConsoleJumpsToAnySlide() throws {
  try withStage { fixture in
    let runtime = fixture.runtime
    #expect(runtime.actions?.slides == [])
    try runtime.execute([
      "avatar.deck.open",
      #"{"slides":[{"card":{"title":"One"}},{"card":{"text":"No title"},"notes":"Smile"}]}"#,
    ])
    #expect(
      runtime.actions?.slides == [
        StageAction("1 · One", .goDeck, "1", isOn: true), StageAction("2", .goDeck, "2"),
      ])
    try runtime.execute(["avatar.deck.go", "2"])
    #expect(runtime.actions?.slides.map(\.isOn) == [false, true])
  }
}

@MainActor @Test func theFigureLooksInOneOfThreeDirections() throws {
  try withStage { fixture in
    #expect(fixture.runtime.actions?.directions.map(\.isOn) == [false, true, false])
    try fixture.runtime.execute(["avatar.turn", "60"])
    #expect(fixture.runtime.actions?.directions.map(\.isOn) == [false, false, true])
  }
}
