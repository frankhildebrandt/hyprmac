import Foundation
import HyprAvatarControl
import Testing

@testable import HyprAvatarApp

@Test func theProjectionAdvancesOnlyWhenTheGlassOpens() throws {
  var state = try StageState(light: "day", camera: .auto, lights: LightTable())
  let start = Date(timeIntervalSinceReferenceDate: 0)
  var slide = Display(source: "a", side: .right)
  for (i, style) in [Display.Projection.unfold, .scan, .tiles, .line, .unfold].enumerated() {
    let time = start.addingTimeInterval(Double(i) * 5)
    state.show(slide, now: time)
    #expect(state.display?.projection == style)
    var other = Display(source: "b", side: slide.side)
    other.projection = .line
    other.transition = .wipe
    state.show(other, now: time.addingTimeInterval(1.3))
    #expect(state.display?.projection == style)
    #expect(state.display?.transition == .wipe)
    slide.side = slide.side == .right ? .left : .right
  }
}

@Test func aDetailSlideKeepsTheProjectionWaitingForTheOtherSide() throws {
  let plan = try DeckPlan(
    #"""
    {"projection":"tiles","slides":[
      {"card":{"title":"First"},"side":"right"},
      {"card":{"title":"Second"},"side":"left","projection":"line","seconds":0.5},
      {"point":{"x":0.2,"y":0.3},"zoom":2}
    ]}
    """#)
  let deck = try plan.deck(pages: [], side: .right) { $0 }
  var state = try StageState(light: "day", camera: .auto, lights: LightTable())
  for (slide, time) in zip(deck.slides, [0.0, 5, 5.5]) {
    state.show(slide.display, now: Date(timeIntervalSinceReferenceDate: time))
  }
  #expect(state.display?.projection == .line)
}

@Test func onlyTheLastPendingProjectionCountsAfterRemoval() throws {
  var state = try StageState(light: "day", camera: .auto, lights: LightTable())
  let start = Date(timeIntervalSinceReferenceDate: 700)
  var slide = Display(source: "a", side: .right)
  slide.projection = .scan
  state.show(slide, now: start)
  state.show(nil, now: start.addingTimeInterval(0.5))
  slide.projection = .unfold
  state.show(slide, now: start.addingTimeInterval(0.6))
  slide.projection = .line
  state.show(slide, now: start.addingTimeInterval(0.7))
  #expect(state.display?.projection == .line)
  state.show(nil, now: start.addingTimeInterval(1))
  slide.projection = nil
  state.show(slide, now: start.addingTimeInterval(1.5))
  #expect(state.display?.projection == .tiles)
  slide.side = .left
  state.show(slide, now: start.addingTimeInterval(1.61))
  #expect(state.display?.projection == .line)
}

@Test func aDetailKeepsTheExplicitProjectionOfAPendingOpening() throws {
  var state = try StageState(light: "day", camera: .auto, lights: LightTable())
  let start = Date(timeIntervalSinceReferenceDate: 700)
  state.show(Display(source: "a", side: .right), now: start)
  let pending = try DisplayPatch(#"{"side":"left","projection":"line"}"#)
    .applied(to: state.display, sources: [], side: .right)
  state.show(pending, now: start.addingTimeInterval(2))
  let detail = try DisplayPatch(#"{"zoom":2,"point":{"x":0.2,"y":0.3}}"#)
    .applied(to: state.display, sources: [], side: .right)
  state.show(detail, now: start.addingTimeInterval(2.2))
  #expect(state.display?.projection == .line)
}

@Test(arguments: [0.0, 10.0, 800_000_000.0])
func theClosingDeadlineBelongsToTheNewOpening(_ offset: Double) throws {
  var state = try StageState(light: "day", camera: .auto, lights: LightTable())
  let start = Date(timeIntervalSinceReferenceDate: offset)
  state.show(Display(source: "a", side: .right), now: start)
  var slide = Display(source: "b", side: .left)
  state.show(slide, now: start.addingTimeInterval(0.6))
  slide.projection = .unfold
  state.show(slide, now: start.addingTimeInterval(1.7))
  #expect(state.display?.projection == .scan)
  state.show(nil, now: start.addingTimeInterval(4))
  slide.projection = nil
  state.show(slide, now: start.addingTimeInterval(5.35))
  #expect(state.display?.projection == .tiles)
}

@MainActor @Test func resettingTheSceneClosesTheProjectionWithoutRepeatingIt() throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  let show = ["avatar.display.set", #"{"card":{"title":"Hi"}}"#]
  try fixture.runtime.execute(show)
  #expect(fixture.shown.last?.display?.projection == .unfold)
  try fixture.runtime.execute(["avatar.scene.reset"])
  try fixture.runtime.execute(show)
  #expect(fixture.shown.last?.display?.projection == .scan)
}
