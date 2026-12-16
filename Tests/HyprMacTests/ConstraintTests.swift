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

@Test func masterUsesTheFullWidthAboveTheStackWhenTwoColumnsCannotFit() throws {
  var d = Desktop()
  d.connect(["right": portrait])
  for id in ["primary", "chat", "bot", "call"] { d.add(id, on: "right") }
  try d.execute(["layout.set", "master"])
  let sizes = ["primary": CGSize(width: 700, height: 0), "chat": CGSize(width: 800, height: 0)]
  let frames = d.frames(gap: 8, minimums: sizes)
  #expect(frames["primary"] == CGRect(x: 3848, y: -490, width: 1424, height: 1378))
  #expect(frames["chat"] == CGRect(x: 3848, y: 896, width: 1424, height: 371))
  #expect(frames["call"] == CGRect(x: 3848, y: 1654, width: 1424, height: 370))
  #expect(d.frames(gap: 8, excluding: ["chat"], minimums: sizes)["primary"]?.width == 779)
}

@Test func topMasterReservesRoomForEveryConfirmedStackHeight() throws {
  var d = Desktop()
  d.connect(["right": portrait])
  for id in ["primary", "chat", "bot", "call"] { d.add(id, on: "right") }
  try d.execute(["layout.set", "master"])
  let sizes = [
    "primary": CGSize(width: 700, height: 0), "chat": CGSize(width: 800, height: 500),
    "bot": CGSize(width: 0, height: 350), "call": CGSize(width: 0, height: 480),
  ]
  let frames = d.frames(gap: 8, minimums: sizes)
  #expect(frames["primary"]?.height == 1160)
  #expect(frames["chat"]?.height == 500)
  #expect(frames["bot"]?.height == 350)
  #expect(frames["call"]?.height == 480)
  #expect(frames["call"]?.maxY == 2024)
}
