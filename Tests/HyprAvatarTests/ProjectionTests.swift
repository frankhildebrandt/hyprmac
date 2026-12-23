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
