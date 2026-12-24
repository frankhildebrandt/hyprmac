import Foundation
import HyprIPC
import Synchronization
import Testing

@testable import HyprMacKit

@Test func directCallsOnlyAskTheTargetAppForItsCatalog() throws {
  let fixture = try ToolFixture()
  let voice = try LocalServer(directory: Endpoint.voice.directory(session: fixture.session)) { _ in
    Issue.record("An avatar call contacted HyprVoice")
    return nil
  }
  defer { voice.stop() }
  let avatar = try LocalServer(directory: Endpoint.avatar.directory(session: fixture.session)) {
    Wire.reply($0, commands: [Action("avatar.demo", [], "Demo")], app: .avatar) { _ in [:] }
  }
  defer { avatar.stop() }

  #expect(try fixture.run(["avatar", "demo"]).status == 0)
  #expect(try fixture.run(["avatar.demo"]).status == 0)
  #expect(try fixture.call("avatar_demo", arguments: [:])["result"] != nil)
}

@Test func directCallsWaitForASlowCatalogAndExecuteOnce() throws {
  let fixture = try ToolFixture()
  let calls = Mutex(0)
  let avatar = try LocalServer(directory: Endpoint.avatar.directory(session: fixture.session)) {
    if (try? Wire.decode($0)["method"] as? String) == "tools/catalog" {
      Thread.sleep(forTimeInterval: 0.31)
    }
    return Wire.reply($0, commands: [Action("avatar.demo", [], "Demo")], app: .avatar) { _ in
      calls.withLock { $0 += 1 }
      return [:]
    }
  }
  defer { avatar.stop() }

  #expect(try fixture.run(["avatar", "demo"]).status == 0)
  #expect(try fixture.call("avatar_demo", arguments: [:])["result"] != nil)
  #expect(calls.withLock { $0 } == 2)
}

@Test func directCallsReportTheUnresponsiveTargetInsteadOfAnUnknownMethod() throws {
  let fixture = try ToolFixture()
  let stall = DispatchGroup()
  stall.enter()
  let avatar = try LocalServer(directory: Endpoint.avatar.directory(session: fixture.session)) {
    _ in
    _ = stall.wait(timeout: .now() + 8)
    return nil
  }
  defer { avatar.stop() }

  let reply = try fixture.call("avatar_demo", arguments: [:])
  stall.leave()
  let error = try #require(reply["error"] as? Message)
  #expect(reply["id"] as? Int == 9)
  #expect(error["code"] as? Int == -32000)
  #expect((error["message"] as? String)?.contains("timed out") == true)
  let cli = try fixture.run(["avatar", "demo"])
  #expect(cli.status != 0)
  #expect(cli.output.contains("Missing or incomplete reply"))
}

@Test func aTargetedCallDoesNotReplaceTheFullNotificationBaseline() throws {
  let fixture = try ToolFixture()
  try fixture.install(.voice)
  let avatar = try LocalServer(directory: Endpoint.avatar.directory(session: fixture.session)) {
    Wire.reply($0, commands: [Action("avatar.demo", [], "Demo")], app: .avatar) { _ in [:] }
  }
  defer { avatar.stop() }
  let client = try ToolConnection(fixture)
  try client.initialize()
  try #require(try client.call("avatar_demo")["result"] != nil)
  try client.send("ping", id: 2)
  #expect(try client.next()?["id"] as? Int == 2)
  #expect(try client.next(timeout: 1200) == nil)
}
