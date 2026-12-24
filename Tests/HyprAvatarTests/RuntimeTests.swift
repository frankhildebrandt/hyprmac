import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

@MainActor @Test func avatarSocketDescribesTheCompiledCommandsWithoutTouchingTheStage() async throws
{
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  let shown = fixture.shown.count
  let reply = try await fixture.call("tools/catalog")
  let catalog = try #require(reply["result"] as? Message)
  let actions = try #require(catalog["commands"] as? [Message])
  #expect(actions.contains { $0["name"] as? String == "avatar.scene.set" })
  #expect(catalog["bundleIdentifier"] as? String == "de.frankhildebrandt.HyprAvatar")
  #expect(fixture.shown.count == shown)
  #expect(fixture.actions.isEmpty)
}

@MainActor @Test func aSceneFromTheSocketReachesTheStageAndTheStatus() async throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  let reply = try await fixture.call("avatar.scene.set", ["scene": ["ambient": 0.25]])
  #expect(reply["error"] == nil)
  #expect(fixture.shown.last?.room.ambient == 0.25)
  let status = try #require(try await fixture.call("avatar.status")["result"] as? Message)
  let scene = try #require(status["scene"] as? Message)
  #expect((scene["room"] as? Message)?["ambient"] as? Double == 0.25)
  #expect(status["stage"] as? String == "ready")
  #expect((status["lights"] as? [String])?.contains("stage") == true)
}

@MainActor @Test func aFailedCommandReportsItsReasonAndShowsNothing() async throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  let count = fixture.shown.count
  let reply = try await fixture.call("avatar.light", ["light": "missing"])
  let error = try #require(reply["error"] as? Message)
  #expect((error["message"] as? String)?.contains("missing") == true)
  #expect(fixture.shown.count == count)
}

@MainActor @Test func aBrokenConfigurationKeepsTheLastOneAndIsReported() async throws {
  let fixture = try RuntimeFixture(config: #"light("mine", { ambient = 0.5 })"#)
  defer { fixture.close() }
  try fixture.runtime.start()
  try fixture.runtime.execute(["avatar.light", "mine"])
  try fixture.write("light(")
  #expect(throws: CommandError.self) { try fixture.runtime.execute(["avatar.reload"]) }
  let status = try fixture.runtime.execute(["avatar.status"])
  #expect((status["configError"] as? String)?.isEmpty == false)
  #expect((status["lights"] as? [String])?.contains("mine") == true)
}

@MainActor @Test func reloadingShowsAnEditedLightAtOnce() async throws {
  let fixture = try RuntimeFixture(config: #"light("mine", { ambient = 0.5 })"#)
  defer { fixture.close() }
  try fixture.runtime.start()
  try fixture.runtime.execute(["avatar.light", "mine"])
  try fixture.runtime.execute(["avatar.move", "1", "0"])
  try fixture.write(#"light("mine", { ambient = 0.9 })"#)
  try fixture.runtime.execute(["avatar.reload"])
  #expect(fixture.shown.last?.room.ambient == 0.9)
  #expect(fixture.shown.last?.avatar.x == 1)
}

@MainActor @Test func windowActionsAreLeftToTheApplication() async throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  _ = try await fixture.call("avatar.activate")
  _ = try await fixture.call("avatar.quit")
  #expect(fixture.actions == [.activate, .quit])
}

@MainActor @Test func aPictureIsSavedForTheAgentThatAskedForIt() async throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  let reply = try await fixture.call("avatar.picture")
  let file = try #require((reply["result"] as? Message)?["file"] as? String)
  #expect(try String(contentsOfFile: file, encoding: .utf8) == "png")
}
