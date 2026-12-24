import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

@MainActor @Test func theMicrophoneModeStaysUntilItIsTurnedOff() async throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  #expect(fixture.shown.last?.microphone == nil)
  #expect(try await fixture.call("avatar.microphone", ["mode": "on"])["error"] == nil)
  #expect(fixture.shown.last?.microphone == true)
  try fixture.runtime.execute(["avatar.gesture", "wave"])
  let scene = try fixture.runtime.execute(["avatar.status"])["scene"] as? Message
  #expect(scene?["microphone"] as? Bool == true)
  try fixture.runtime.execute(["avatar.microphone", "off"])
  #expect(fixture.shown.last?.microphone == nil)
}

@MainActor @Test func oneShortcutTurnsTheMicrophoneOnAndOff() throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  #expect(try fixture.runtime.execute(["avatar.microphone", "toggle"])["on"] as? Bool == true)
  #expect(try fixture.runtime.execute(["avatar.microphone", "toggle"])["on"] as? Bool == false)
  #expect(fixture.shown.last?.microphone == nil)
}

/// Nobody should be heard without having asked for it.
@MainActor @Test func aRestartAndAResetTurnTheMicrophoneOff() throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  try fixture.runtime.execute(["avatar.microphone", "on"])
  try fixture.runtime.execute(["avatar.scene.reset"])
  #expect(fixture.shown.last?.microphone == nil)
  try fixture.runtime.execute(["avatar.microphone", "on"])
  fixture.restart()
  try fixture.runtime.start()
  #expect(fixture.shown.last?.microphone == nil)
}

@MainActor @Test func aFilmOfATalkDoesNotListen() throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  try fixture.runtime.execute(["avatar.microphone", "on"])
  let state = try #require(fixture.shown.last)
  #expect(state.beforeTalk(LightTable(), [:]).microphone == nil)
}

@MainActor @Test func aMissingMicrophoneEndsTheModeAndNamesTheReason() throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  try fixture.runtime.execute(["avatar.microphone", "on"])
  fixture.runtime.microphoneFailed("No access")
  #expect(fixture.shown.last?.microphone == nil)
  let notice = try #require(fixture.shown.last?.notices?.last)
  #expect(notice.kind == .error && notice.text == "No access")
}
