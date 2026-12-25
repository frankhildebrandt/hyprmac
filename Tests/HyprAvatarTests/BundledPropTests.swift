import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private let id = "open-points"
private let place = ["avatar.prop.set", #"{"id":"open-points","x":2}"#]
private let show = ["avatar.prop.call", id, "show", #"{"entries":"1 Colour\n2 Room"}"#]

@MainActor private func withFreshApp(_ check: (RuntimeFixture) throws -> Void) throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  try check(fixture)
}

@MainActor @Test func aFreshAppBringsThePropForOpenPoints() throws {
  try withFreshApp { fixture in
    let props = try fixture.runtime.execute(["avatar.prop.list"])["props"] as? [Message]
    let prop = try #require(props?.first { $0["addon"] as? String == id })
    #expect((prop["functions"] as? Message)?["show"] != nil)
    #expect(fixture.questions.isEmpty)
    #expect(
      fixture.runtime.actions?.props.map(\.args) == [["avatar.prop.set", #"{"id":"\#(id)"}"#]])
  }
}

@MainActor @Test func theBundledPropShowsTheOpenPointsOfACall() throws {
  try withFreshApp { fixture in
    try fixture.runtime.execute(place)
    try fixture.runtime.execute(show)
    let prop = try #require(fixture.shown.last?.props.first)
    #expect(prop.calls["show"]?.values == ["entries": .text("1 Colour\n2 Room")])
  }
}

@MainActor @Test func theBundledPropCannotBeRemovedOrReplaced() throws {
  try withFreshApp { fixture in
    let removal = #expect(throws: CommandError.self) {
      try fixture.runtime.execute(["avatar.addon.remove", id])
    }
    #expect(removal?.message.contains("belongs to HyprAvatar") == true)
    let folder = try fixture.addon(id)
    let installation = #expect(throws: CommandError.self) {
      try fixture.runtime.execute(["avatar.addon.install", folder])
    }
    #expect(installation?.message.contains("reserved") == true)
  }
}

/// Somebody can have installed an add-on with this ID before HyprAvatar brought its own.
@MainActor @Test func theBundledPropGoesBeforeAnOlderAddonOfTheSameID() throws {
  try withFreshApp { fixture in
    let old = try fixture.addon(id)
    fixture.runtime.stop()
    try FileManager.default.copyItem(
      atPath: old, toPath: fixture.environment.addons.appending(path: id).path)
    fixture.restart()
    try fixture.runtime.start()
    try fixture.runtime.execute(place)
    try fixture.runtime.execute(show)
  }
}

@MainActor @Test func theBundledPropIsBackAfterARestart() throws {
  try withFreshApp { fixture in
    for args in [place, show] { try fixture.runtime.execute(args) }
    let before = try #require(fixture.shown.last?.props)
    fixture.restart()
    try fixture.runtime.start()
    let after = try #require(fixture.shown.last?.props)
    #expect(after.map(\.id) == [id] && after[0].x == 2 && after[0].calls == before[0].calls)
  }
}

/// Its address stays the same, so only the declaration tells that a newer app takes other values.
@MainActor @Test func aSavedBundledPropFollowsTheDeclarationOfANewerApp() throws {
  try withFreshApp { fixture in
    for args in [place, show] { try fixture.runtime.execute(args) }
    fixture.runtime.stop()
    let scene = try String(contentsOf: fixture.environment.scene, encoding: .utf8)
    try scene.replacing(#""show":"#, with: #""present":"#)
      .write(to: fixture.environment.scene, atomically: true, encoding: .utf8)
    fixture.restart()
    try fixture.runtime.start()
    let prop = try #require(fixture.shown.last?.props.first)
    #expect(prop.x == 2 && Set(prop.calls.keys) == ["show"])
    try fixture.runtime.execute(show)
  }
}

@MainActor @Test func onlyTheAppServesTheFilesOfItsOwnProp() {
  let served = StageFiles(
    directory: URL(filePath: "/stage"), addons: URL(filePath: "/addons"), pictures: nil)
  #expect(served.resolve("/addons/\(id)/0/main.mjs")?.file.path == "/stage/addons/\(id)/main.mjs")
  let still = StageFiles(directory: URL(filePath: "/stage"), addons: nil, pictures: nil)
  #expect(still.resolve("/addons/\(id)/0/main.mjs")?.file.path == "/stage/addons/\(id)/main.mjs")
}
