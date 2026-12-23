import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

/// Uses a private test session. No window opens and no global shortcut is registered.
@MainActor private final class Fixture {
  let environment: AvatarEnvironment
  var shown: [StageState] = []
  var actions: [AvatarCommand] = []
  private(set) lazy var runtime = AvatarRuntime(
    environment: environment, register: { _ in },
    present: { [weak self] in self?.shown.append($0) },
    perform: { [weak self] in self?.actions.append($0) }, activity: { ["stage": "ready"] })

  init(config: String? = nil) throws {
    environment = try AvatarEnvironment(sessionID: UUID().uuidString)
    if let config { try write(config) }
  }

  func write(_ config: String) throws {
    try FileManager.default.createDirectory(
      at: environment.root, withIntermediateDirectories: true,
      attributes: [.posixPermissions: 0o700])
    try config.write(to: environment.config, atomically: true, encoding: .utf8)
  }

  func call(_ method: String, _ params: Message = [:]) async throws -> Message {
    let line = try Wire.encode(["jsonrpc": "2.0", "id": 1, "method": method, "params": params])
    let reply = try await Endpoint.avatar.exchange(line, session: environment.session)
    return try Wire.decode(reply)
  }

  func close() {
    runtime.stop()
    try? FileManager.default.removeItem(at: environment.root)
  }
}

@MainActor @Test func aSceneFromTheSocketReachesTheStageAndTheStatus() async throws {
  let fixture = try Fixture()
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
  let fixture = try Fixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  let count = fixture.shown.count
  let reply = try await fixture.call("avatar.light", ["light": "missing"])
  let error = try #require(reply["error"] as? Message)
  #expect((error["message"] as? String)?.contains("missing") == true)
  #expect(fixture.shown.count == count)
}

@MainActor @Test func aBrokenConfigurationKeepsTheLastOneAndIsReported() async throws {
  let fixture = try Fixture(config: #"light("mine", { ambient = 0.5 })"#)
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
  let fixture = try Fixture(config: #"light("mine", { ambient = 0.5 })"#)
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
  let fixture = try Fixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  _ = try await fixture.call("avatar.activate")
  _ = try await fixture.call("avatar.quit")
  #expect(fixture.actions == [.activate, .quit])
}
