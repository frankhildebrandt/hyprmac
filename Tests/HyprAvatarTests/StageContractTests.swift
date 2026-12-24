import Foundation
import Testing

@testable import HyprAvatarApp
@testable import HyprAvatarControl

/// The names and limits that both sides use. contract.test.mjs compares the same file with the stage.
private struct Contract: Decodable {
  let gestures, moods, effects, cameras, notices, sizes, projections, transitions: Set<String>
  let historyLimit: Int
}

private func names<Choice: CaseIterable & RawRepresentable<String>>(_: Choice.Type) -> Set<String> {
  Set(Choice.allCases.map(\.rawValue))
}

@Test func theStageListsEveryNameOfTheApp() throws {
  let file = URL(filePath: #filePath).deletingLastPathComponent()
    .appending(path: "../../AvatarStage/test/contract.json").standardized
  let contract = try JSONDecoder().decode(Contract.self, from: Data(contentsOf: file))
  #expect(contract.gestures == names(Gesture.self))
  #expect(contract.moods == names(Mood.self))
  #expect(contract.effects == names(Effect.self))
  #expect(contract.cameras == names(CameraShot.self))
  #expect(contract.notices == names(Notice.Kind.self))
  #expect(contract.sizes == names(Display.Size.self))
  #expect(contract.projections == names(Display.Projection.self))
  #expect(contract.transitions == names(Display.Transition.self))
  #expect(contract.historyLimit == Card.Tile.historyLimit)
}

/// The stage closes the glass for 1.1 seconds. ProjectionTests covers the moment when that time is over.
@Test func aProjectionCanStillBeReplacedJustBeforeTheGlassHasClosed() throws {
  var state = try StageState(light: "day", camera: .auto, lights: LightTable())
  let start = Date(timeIntervalSinceReferenceDate: 0)
  state.show(Display(source: "a", side: .right), now: start)
  var slide = Display(source: "b", side: .left)
  state.show(slide, now: start.addingTimeInterval(2))
  slide.projection = .line
  state.show(slide, now: start.addingTimeInterval(3.09))
  #expect(state.display?.projection == .line)
}
