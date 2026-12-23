import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private let show = #"""
  {"slides":[{"card":{"title":"a"}},
  {"card":{"title":"b"},"commands":[["avatar.light","stage"],["avatar.camera","wide"],["avatar.gesture","wave"]]},
  {"card":{"title":"c"},"commands":[["avatar.move",1,0.5],["avatar.mood","happy"],["avatar.light","day"]]},
  {"card":{"title":"d"}}],"loop":true%}
  """#

/// A talk whose slides change the stage.
@MainActor private struct Show {
  let fixture: RuntimeFixture
  var state: StageState { get throws { try #require(fixture.shown.last) } }
  /// The light, the camera, the place and the mood.
  var stage: [String] {
    get throws {
      let state = try state
      return [
        state.light ?? "", state.camera.rawValue, String(state.avatar.x),
        state.avatar.mood?.rawValue ?? "",
      ]
    }
  }

  init(_ more: String = "") throws {
    fixture = try RuntimeFixture()
    try fixture.runtime.start()
    try run("avatar.deck.open", show.replacing("%", with: more))
  }
  func run(_ args: String...) throws { try fixture.runtime.execute(args) }
}

private let start = ["holodeck", "auto", "0.0", ""]
private let second = ["stage", "wide", "0.0", ""]
private let third = ["day", "wide", "1.0", "happy"]

@MainActor @Test func everySlideHasTheSameStageFromBothSides() throws {
  let show = try Show()
  defer { show.fixture.close() }
  for stage in [second, third, third] {
    try show.run("avatar.deck.go", "next")
    #expect(try show.stage == stage)
  }
  for stage in [third, second, start] {
    try show.run("avatar.deck.go", "previous")
    #expect(try show.stage == stage)
  }
  try show.run("avatar.deck.go", "4")
  #expect(try show.stage == third)
  let gestures = try show.state.avatar.gesture?.serial
  try show.run("avatar.deck.go", "3")
  #expect(try show.stage == third && show.state.avatar.gesture?.serial == gestures)
}

@MainActor @Test func aLoopBeginsAgainOnItsFirstStage() throws {
  let show = try Show()
  defer { show.fixture.close() }
  try show.run("avatar.deck.go", "last")
  #expect(try show.stage == third)
  try show.run("avatar.deck.go", "next")
  #expect(try show.stage == start)
}

@MainActor @Test func aTalkThatBeginsInTheMiddleHasTheStageOfTheSlidesBefore() throws {
  let show = try Show(#","slide":4"#)
  defer { show.fixture.close() }
  #expect(try show.stage == third && show.state.avatar.gesture == nil)
  try show.run("avatar.deck.go", "first")
  #expect(try show.stage == start)
  try show.run("avatar.deck.go", "3")
  try show.run("avatar.deck.close")
  #expect(try show.stage == start)
}

@MainActor @Test func theFirstStageOutlivesARestartWithItsPhoto() throws {
  let show = try Show()
  defer { show.fixture.close() }
  let photo = show.fixture.environment.root.appending(path: "bay.png")
  try save(redAndBlue(), to: photo)
  try show.run("avatar.photo.set", #"{"file":"\#(photo.path)"}"#)
  try show.run(
    "avatar.deck.open",
    #"{"slides":[{"card":{"title":"a"}},{"card":{"title":"b"},"commands":[["avatar.light","holodeck"]]}]}"#
  )
  let source = try #require(try show.state.photo?.source)
  try show.run("avatar.deck.go", "next")
  #expect(try show.state.photo == nil)
  show.fixture.restart()
  try show.fixture.runtime.start()
  try show.run("avatar.deck.go", "previous")
  #expect(try show.state.photo?.source == source)
  #expect(
    FileManager.default.fileExists(
      atPath: show.fixture.environment.root.appending(path: source).path))
  #expect(try show.state.message()["opening"] == nil)
}

@MainActor @Test func aTalkWithoutCommandsLeavesTheStageAlone() throws {
  let show = try Show()
  defer { show.fixture.close() }
  try show.run("avatar.deck.open", #"{"slides":[{"card":{"title":"a"}},{"card":{"title":"b"}}]}"#)
  try show.run("avatar.deck.go", "next")
  try show.run("avatar.light", "day")
  try show.run("avatar.deck.go", "previous")
  #expect(try show.stage[0] == "day")
}

@MainActor @Test func afterATalkTheStageIsAsItWasBefore() throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  func run(_ args: String...) throws { try fixture.runtime.execute(args) }
  func scene() throws -> StageState { try #require(fixture.shown.last) }
  try fixture.runtime.start()
  try run("avatar.light", "evening")
  try run("avatar.notice.set", #"{"id":"mail","title":"Post","seconds":0}"#)
  try run(
    "avatar.deck.open",
    #"""
    {"slides":[{"card":{"title":"a"},"say":"Hallo.","commands":[["avatar.mood","happy"],["avatar.light","day"],
    ["avatar.notice.set","{\"id\":\"build\",\"title\":\"Läuft\",\"progress\":0.5}"]]}]}
    """#)
  #expect(try scene().notices?.count == 2 && scene().light == "day")
  try run("avatar.deck.close")
  let after = try scene()
  #expect(after.light == "evening" && after.avatar.mood == nil && after.display == nil)
  #expect(after.notices?.map(\.id) == ["mail"] && after.speech == nil && after.opening == nil)
}

@MainActor @Test func theNextTalkBeginsOnTheStageBeforeTheLastOne() throws {
  let show = try Show()
  defer { show.fixture.close() }
  try show.run("avatar.deck.go", "3")
  try show.run("avatar.deck.open", #"{"slides":[{"card":{"title":"a"}}]}"#)
  #expect(try show.stage == start)
}

/// The slides only undo their own changes, on the way back and at the end.
@MainActor @Test func whatSomebodyChangesDuringATalkStays() throws {
  let show = try Show()
  defer { show.fixture.close() }
  try show.run("avatar.deck.go", "3")
  try show.run("avatar.camera", "full")
  let own = ["holodeck", "full", "0.0", ""]
  try show.run("avatar.deck.go", "first")
  #expect(try show.stage == own)
  try show.run("avatar.deck.go", "3")
  try show.run("avatar.deck.close")
  #expect(try show.stage == own)
}

@MainActor @Test func aTalkThatPlaysByItselfTidiesUpAfterItsLastSlide() throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  try fixture.runtime.execute([
    "avatar.deck.open",
    #"{"autoplay":true,"seconds":60,"slides":[{"card":{"title":"a"}},{"card":{"title":"b"}}]}"#,
  ])
  fixture.runtime.director?.playOn()
  #expect(fixture.shown.last?.deck?.summary["slide"] as? Int == 2)
  fixture.runtime.director?.playOn()
  #expect(fixture.shown.last?.deck == nil && fixture.shown.last?.display == nil)
}

@Test func theLastSlideStaysALittleLonger() throws {
  var deck = try DeckPlan(
    #"{"autoplay":true,"seconds":2,"slides":[{"card":{"title":"a"}},{"card":{"title":"b"}}]}"#
  ).deck(pages: [], side: .right) { $0 }
  #expect(deck.duration() == 2 && !deck.isAtEnd)
  try deck.go("next")
  #expect(deck.duration() == 7 && deck.isAtEnd && deck.isPlaying)
}
