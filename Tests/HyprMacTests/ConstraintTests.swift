import CoreGraphics
import Testing

@testable import HyprMacKit

private let portrait = CGRect(x: 3840, y: -498, width: 1440, height: 2530)

@Test func dwindleLeavesRoomForAnAppThatCannotShrinkToHalfTheWidth() {
  var d = Desktop()
  d.connect(["right": portrait])
  for id in ["top", "chat", "bot", "call"] { d.add(id, on: "right") }
  let frames = d.frames(gap: 8, minimums: ["chat": CGSize(width: 800, height: 0)])
  #expect(frames["chat"] == CGRect(x: 3848, y: 771, width: 800, height: 1253))
  #expect(frames["bot"] == CGRect(x: 4656, y: 771, width: 616, height: 623))
  #expect(frames["call"] == CGRect(x: 4656, y: 1402, width: 616, height: 622))
  #expect(d.frames(gap: 8)["chat"]?.width == 708)
}

@Test func masterFitsTheWidestStackWindowWithoutReplacingThePreferredRatio() throws {
  var d = Desktop()
  d.connect(["right": portrait])
  for id in ["primary", "chat", "bot", "call"] { d.add(id, on: "right") }
  try d.execute(["layout.set", "master"])
  let frames = d.frames(gap: 8, minimums: ["chat": CGSize(width: 800, height: 0)])
  #expect(frames["primary"] == CGRect(x: 3848, y: -490, width: 616, height: 2514))
  #expect(frames["call"] == CGRect(x: 4472, y: 1192, width: 800, height: 832))
  #expect(d.frames(gap: 8)["primary"]?.width == 779)
}

@Test func masterSharesTheRemainingHeightAroundATallStackWindow() throws {
  var d = Desktop()
  d.connect(["right": portrait])
  for id in ["primary", "bot", "chat", "call"] { d.add(id, on: "right") }
  try d.execute(["layout.set", "master"])
  let frames = d.frames(gap: 8, minimums: ["chat": CGSize(width: 0, height: 1050)])
  #expect(frames["bot"]?.height == 724)
  #expect(frames["chat"]?.height == 1050)
  #expect(frames["call"]?.height == 724)
  #expect(frames["call"]?.maxY == 2024)
}
