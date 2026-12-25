import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

@MainActor private func withFreshApp(_ check: (RuntimeFixture) throws -> Void) throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  try check(fixture)
}

@MainActor @Test func theFigureMirrorsUntilItIsTurnedOff() throws {
  try withFreshApp { fixture in
    #expect(fixture.shown.last?.mirror == nil)
    #expect(try fixture.runtime.execute(["avatar.mirror", "toggle"])["on"] as? Bool == true)
    try fixture.runtime.execute(["avatar.gesture", "wave"])
    let scene = try fixture.runtime.execute(["avatar.status"])["scene"] as? Message
    #expect(scene?["mirror"] as? Bool == true)
    #expect(try fixture.runtime.execute(["avatar.mirror", "toggle"])["on"] as? Bool == false)
    #expect(fixture.shown.last?.mirror == nil)
  }
}

/// Nobody should be seen without having asked for it.
@MainActor @Test func aRestartAResetAndAFilmMirrorNobody() throws {
  try withFreshApp { fixture in
    try fixture.runtime.execute(["avatar.mirror", "on"])
    let state = try #require(fixture.shown.last)
    #expect(state.beforeTalk(LightTable(), [:]).mirror == nil)
    try fixture.runtime.execute(["avatar.scene.reset"])
    #expect(fixture.shown.last?.mirror == nil)
    try fixture.runtime.execute(["avatar.mirror", "on"])
    fixture.restart()
    try fixture.runtime.start()
    #expect(fixture.shown.last?.mirror == nil)
  }
}
