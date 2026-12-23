import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

@MainActor private struct Talk {
  let fixture: RuntimeFixture

  init() throws {
    fixture = try RuntimeFixture()
    try fixture.runtime.start()
    for name in ["one", "two"] {
      try save(redAndBlue(width: name == "one" ? 160 : 90), to: url(name))
    }
  }

  var display: Display? { fixture.shown.last?.display }
  func url(_ name: String) -> URL {
    fixture.environment.root.appending(path: "work/\(name).png")
  }
  func set(_ name: String, _ more: Message = [:]) throws {
    try set(more.merging(["file": url(name).path]) { $1 })
  }
  func set(_ fields: Message) throws {
    try fixture.runtime.execute(["avatar.display.set", Wire.encode(fields)])
  }
}

@MainActor @Test func aDetailBelongsToItsSlideAndTheSideToTheDisplay() throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  try talk.set("one", ["side": "left"])
  try talk.set(["point": ["x": 0.7, "y": 0.2, "width": 0.1, "height": 0.05], "zoom": 2])
  let detail = try #require(talk.display)
  let point = try #require(detail.point)
  #expect([point.x, point.y, point.width, point.height] == [0.7, 0.2, 0.1, 0.05])
  #expect(detail.zoom == 2 && detail.side == .left)
  try talk.set(["point": NSNull()])
  #expect(talk.display?.point == nil && talk.display?.zoom == 2)
  try talk.set("two", ["transition": "wipe"])
  let next = try #require(talk.display)
  #expect(next.source != detail.source && next.zoom == 1 && next.side == .left)
  #expect(next.transition == .wipe)
  try talk.set(["zoom": 1.5])
  #expect(talk.display?.transition == nil)
  try talk.fixture.runtime.execute(["avatar.display.remove"])
  #expect(talk.display == nil)
}

@MainActor @Test func theDisplayAndThePhotoKeepTheirOwnPictures() throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  try talk.set("one")
  let photo = try Wire.encode(["file": talk.url("two").path])
  try talk.fixture.runtime.execute(["avatar.photo.set", photo])
  try talk.fixture.runtime.execute(["avatar.light", "holodeck"])
  let shown = try #require(talk.display)
  #expect(talk.fixture.shown.last?.photo == nil)
  talk.fixture.restart()
  try talk.fixture.runtime.start()
  #expect(talk.display == shown)
  try FileManager.default.removeItem(
    at: talk.fixture.environment.root.appending(path: String(shown.source.dropFirst())))
  talk.fixture.restart()
  try talk.fixture.runtime.start()
  #expect(talk.display == nil)
}

@MainActor @Test func aNewDisplayOpensOnTheSideWithoutProps() throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  try talk.fixture.install("lamp")
  try talk.fixture.runtime.execute(["avatar.prop.set", #"{"id":"lamp","x":1.2}"#])
  try talk.set("one")
  #expect(talk.display?.side == .left)
  try talk.fixture.runtime.execute(["avatar.display.remove"])
  try talk.fixture.runtime.execute(["avatar.prop.set", #"{"id":"lamp","x":-1.2}"#])
  try talk.set("one")
  #expect(talk.display?.side == .right)
}

@Test(arguments: [
  "{}", #"{"file":"one.png"}"#, #"{"side":"top"}"#, #"{"zoom":9}"#, #"{"transition":"spin"}"#,
  #"{"projection":"wipe"}"#, #"{"projection":1}"#,
  #"{"point":{"x":0.5}}"#, #"{"point":{"x":0.5,"y":2}}"#, #"{"point":{"x":0.5,"y":0.5,"r":1}}"#,
  #"{"point":7}"#, #"{"title":"One"}"#, #"{"point":{"x":0.5,"y":0.5,"width":0.2}}"#,
])
func anInvalidDisplayIsRejected(_ json: String) {
  #expect(throws: CommandError.self) {
    try AvatarCommand.validated(["avatar.display.set", json])
  }
}

@MainActor @Test func aCardKeepsItsOwnCopyOfAPicture() throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  try talk.set(["card": ["title": "Bay", "picture": talk.url("one").path]])
  let shown = try #require(talk.display)
  #expect(shown.card?.picture?.hasPrefix("/slides/") == true)
  try FileManager.default.removeItem(at: talk.url("one"))
  talk.fixture.restart()
  try talk.fixture.runtime.start()
  #expect(talk.display == shown)
  let slides = talk.fixture.environment.root.appending(path: "slides")
  #expect(try FileManager.default.contentsOfDirectory(atPath: slides.path).count == 1)
  talk.fixture.runtime.stop()
  try FileManager.default.removeItem(at: slides)
  talk.fixture.restart()
  try talk.fixture.runtime.start()
  #expect(talk.display == nil)
}

@Test(arguments: ["unfold", "scan", "tiles", "line"])
func projectionAndSlideTransitionAreIndependent(_ projection: String) throws {
  let json = #"{"card":{"title":"Hi"},"projection":"\#(projection)","transition":"slide"}"#
  let slide = try DisplayPatch(json).applied(to: nil, sources: [], side: .right)
  let fields = try Wire.decode(String(decoding: JSONEncoder().encode(slide), as: UTF8.self))
  #expect(fields["projection"] as? String == projection)
  #expect(slide.transition == .slide)
}
