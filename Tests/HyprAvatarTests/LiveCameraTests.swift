import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private let choose = ["avatar.use", "live"]

@MainActor private func withFreshApp(_ check: (RuntimeFixture) throws -> Void) throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  try check(fixture)
}

@MainActor @Test func aFreshAppOffersTheLiveFigureToAgentsAndInTheMenu() throws {
  try withFreshApp { fixture in
    let addons = try fixture.runtime.execute(["avatar.addon.list"])["addons"] as? [Message]
    let live = try #require(addons?.first { $0["addon"] as? String == "live" })
    #expect(live["kind"] as? String == "avatar" && live["onStage"] as? Bool == false)
    #expect(Set((live["functions"] as? Message ?? [:]).keys) == ["align", "look"])
    #expect(addons?.contains { $0["addon"] as? String == "open-points" } == false)
    #expect(fixture.runtime.actions?.figures.map(\.args) == [["avatar.use", "axo"], choose])
    try fixture.runtime.execute(choose)
    #expect(fixture.shown.last?.figure.addon == "live")
    #expect(fixture.runtime.actions?.gestures.isEmpty == true)
  }
}

/// Nobody should be seen without having asked for it.
@MainActor @Test func aRestartAndAResetTurnTheCameraOff() throws {
  try withFreshApp { fixture in
    try fixture.runtime.execute(choose)
    try fixture.runtime.execute(["avatar.scene.reset"])
    #expect(fixture.shown.last?.figure == .axo)
    try fixture.runtime.execute(choose)
    fixture.restart()
    try fixture.runtime.start()
    #expect(fixture.shown.last?.figure == .axo)
  }
}

@MainActor @Test func aFilmOfATalkShowsNobodyLive() throws {
  try withFreshApp { fixture in
    try fixture.runtime.execute(choose)
    let state = try #require(fixture.shown.last)
    #expect(state.beforeTalk(LightTable(), [:]).figure == .axo)
  }
}

@MainActor @Test func aNoticeStaysOnlyUntilThePictureArrives() throws {
  try withFreshApp { fixture in
    try fixture.runtime.execute(choose)
    fixture.runtime.cameraChanged(true)
    #expect(fixture.shown.last?.notices == nil)
    fixture.runtime.cameraChanged(false)
    #expect(fixture.shown.last?.notices?.map(\.kind) == [.warning])
    fixture.runtime.cameraChanged(true)
    #expect(fixture.shown.last?.notices == nil)
  }
}
