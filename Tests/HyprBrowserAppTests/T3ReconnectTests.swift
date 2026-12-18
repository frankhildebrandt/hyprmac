import Foundation
import HyprBrowserApp
import HyprIPC
import Testing

@MainActor struct T3ReconnectTests {
  private let connect = ["browser.t3.connect", "Docs", "https://t3.example/mcp"]
  private let status = ["browser.t3.status", "Docs"]
  private let refresh = ["browser.t3.refresh", "Docs"]
  private let original = TestT3Client()

  private func withSession(_ test: (BrowserRuntime) async throws -> Void) async throws {
    let env = try BrowserEnvironment(sessionID: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: env.root) }
    var issued = false
    let runtime = BrowserRuntime(
      environment: env,
      makeT3Client: { [original] _, _ in
        defer { issued = true }
        return issued ? TestT3Client() : original
      }, present: { _, _, _ in })
    try runtime.start(waitingForActivation: true)
    defer { runtime.stop() }
    try runtime.execute(["browser.window.activate", "Docs"])
    try runtime.execute(["browser.t3.open", "Docs", "tab", "t3-thread://v2/env/abc"])
    try await perform(connect, in: runtime)
    try await perform(refresh, in: runtime)
    try await test(runtime)
  }

  private func perform(_ command: [String], in runtime: BrowserRuntime) async throws {
    try runtime.execute(command)
    let deadline = ContinuousClock.now + .seconds(2)
    while try runtime.execute(status)["busy"] as? Bool == true {
      try #require(ContinuousClock.now < deadline)
      await Task.yield()
    }
  }

  private func expireWithOutstandingWrite(in runtime: BrowserRuntime, resumable: Bool) async throws
    -> String
  {
    let tab = try #require(runtime.session?.windows.first?.selection)
    await original.dropReceipts()
    try await perform(["browser.t3.send", "Docs", tab.uuidString, "One message"], in: runtime)
    let id = try #require(try runtime.execute(status)["requestID"] as? String)
    await original.expireSession(resumable: resumable)
    try await perform(refresh, in: runtime)
    return id
  }

  @Test(arguments: [true, false])
  func failedReconnectChecksTheGrantAgainWithoutRetryingTheWrite(_ retained: Bool) async throws {
    try await withSession { runtime in
      let id = try await expireWithOutstandingWrite(in: runtime, resumable: true)
      await original.rejectNextReconnect(retainingGrant: retained)
      try await perform(connect, in: runtime)
      let failed = try runtime.execute(status)
      #expect(failed["connected"] as? Bool == false)
      #expect(failed["canResume"] as? Bool == retained)
      #expect(failed["error"] as? String == "unavailable")
      #expect(failed["requestID"] as? String == (retained ? id : nil))
      let receipt = ["browser.t3.receipt", "Docs", id]
      if retained {
        #expect(try runtime.execute(receipt)["state"] as? String == "unconfirmed")
      } else {
        #expect(throws: CommandError.self) { try runtime.execute(receipt) }
      }
      #expect(await original.connections == 2)
      try await perform(connect, in: runtime)
      #expect(try runtime.execute(status)["connected"] as? Bool == true)
      #expect(try runtime.execute(status)["canLaunch"] as? Bool == !retained)
      #expect(await original.connections == (retained ? 3 : 2))
      #expect(await original.requests.map(\.uuidString) == [id])
    }
  }

  @Test(arguments: [true, false])
  func onlyAnExplicitReconnectWithTheSameGrantKeepsUnconfirmedWrites(_ resumable: Bool) async throws
  {
    try await withSession { runtime in
      let id = try await expireWithOutstandingWrite(in: runtime, resumable: resumable)
      let disconnected = try runtime.execute(status)
      #expect(disconnected["connected"] as? Bool == false)
      #expect(disconnected["canResume"] as? Bool == resumable)
      #expect(disconnected["loaded"] as? Bool == false)
      #expect(await original.connections == 1)
      #expect(throws: CommandError.self) {
        try runtime.execute(["browser.t3.connect", "Docs", "https://other.example/mcp"])
      }
      try await perform(connect, in: runtime)
      let resumed = try runtime.execute(status)
      #expect(resumed["connected"] as? Bool == true)
      #expect(resumed["requestID"] as? String == (resumable ? id : nil))
      #expect(resumed["canLaunch"] as? Bool == !resumable)
      #expect(resumed["canSend"] as? Bool == false)
      #expect(await original.connections == (resumable ? 2 : 1))
      #expect(await original.requests.map(\.uuidString) == [id])
    }
  }
}
