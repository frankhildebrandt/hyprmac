import AppKit
import HyprAvatarControl
import Testing

@testable import HyprAvatarApp

private let files = ProcessInfo.processInfo.environment["HYPRAVATAR_STAGE"]

/// Snow and confetti turn faint in front of a slide, so that it can still be read.
@MainActor
@Test(.enabled(if: files != nil), .timeLimit(.minutes(1)), arguments: [Effect.snow, .confetti])
func particlesTurnFaintInFrontOfTheDisplay(effect: Effect) async throws {
  let stage = StageView(files: URL(filePath: try #require(files)))
  let lights = LightTable()
  var calm = try StageState(light: "night", camera: .auto, lights: lights)
  stage.show(calm)
  while stage.phase == .loading { try await Task.sleep(for: .milliseconds(20)) }
  calm.show(
    try DisplayPatch(#"{"card":{"title":"a"}}"#).applied(to: nil, sources: [], side: .right))
  var busy = calm
  try busy.apply(["avatar.effect", effect.rawValue], lights: lights)

  func picture(_ states: [(StageState, seconds: Double)]) async throws -> NSBitmapImageRep {
    let data = try await stage.still(states, at: 23.5, width: 640, height: 360)
    return try #require(NSBitmapImageRep(data: data))
  }
  let before = try await picture([(calm, seconds: 0)])
  let after = try await picture([(calm, seconds: 0), (busy, seconds: 20)])
  /// How much the effect changes the picture between these columns, on average.
  func change(_ columns: Range<Int>) throws -> Double {
    let points = columns.flatMap { x in (80..<240).map { (x, $0) } }
    let changes = try points.map { x, y in
      let old = try #require(before.colorAt(x: x, y: y))
      let new = try #require(after.colorAt(x: x, y: y))
      return abs(new.greenComponent - old.greenComponent)
    }
    return changes.reduce(0, +) / Double(points.count)
  }
  let beside = try change(20..<140)
  let inside = try change(340..<580)
  #expect(beside > 0.005 && inside < beside / 2, "\(beside) \(inside)")
}
