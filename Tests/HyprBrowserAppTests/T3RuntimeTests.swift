import Foundation
import HyprBrowserApp
import HyprBrowserKit
import HyprIPC
import HyprT3
import Testing

private actor Client: T3Client {
  var readOnly = false
  var granted = true
  func restrictAccess(readOnly: Bool) {
    self.readOnly = readOnly
    granted = readOnly
  }
  var sent: [T3ThreadID] = []
  func connect() -> T3Capabilities { .init(canSend: granted, canLaunch: true) }
  func disconnect() {}
  func projects(cursor: Int?) -> T3Page<T3Project> { .init(items: [], nextCursor: nil) }
  func threads(project: T3ProjectID, cursor: Int?) -> T3Page<T3Thread> {
    .init(items: [], nextCursor: nil)
  }
  func read(_ id: T3ThreadID, before: Int?) -> T3History {
    .init(
      thread: .init(id: id, title: "Private", status: "waiting", readOnly: readOnly),
      messages: [.init(position: 1, role: "user", text: "Confidential")], earlierPosition: nil)
  }
  func send(_ message: String, to id: T3ThreadID) { sent.append(id) }
  func launch(_ message: String, in project: T3ProjectID) -> T3ThreadID {
    .init(environmentID: project.environmentID, threadID: "new")
  }
}

private let open = ["browser.t3.open", "Docs", "tab", "t3-thread://v2/env/abc"]
private let connect = ["browser.t3.connect", "Docs", "https://t3.example/mcp"]
private let status = ["browser.t3.status", "Docs"]

@MainActor private func withRuntime(_ run: (BrowserRuntime, Client) async throws -> Void)
  async throws
{
  let env = try BrowserEnvironment(sessionID: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: env.root) }
  let client = Client()
  let runtime = BrowserRuntime(environment: env, makeT3Client: { _, _ in client }) { _, _, _ in }
  try runtime.start(waitingForActivation: true)
  defer { runtime.stop() }
  try runtime.execute(["browser.window.activate", "Docs"])
  try runtime.execute(open)
  try await run(runtime, client)
}

@Test @MainActor func T3ConnectionIsExplicitAndBoundToTheProfile() async throws {
  try await withRuntime { runtime, _ in
    #expect(try runtime.execute(status)["connected"] as? Bool == false)
    #expect(try runtime.execute(connect)["accepted"] as? Bool == true)
    #expect(try runtime.execute(status)["busy"] as? Bool == true)
    try await waitForT3(runtime)
    #expect(try runtime.execute(status)["connected"] as? Bool == true)
    try runtime.execute(["browser.workspace.create", "private"])
    try runtime.execute(["browser.workspace.switch", "Docs", "private"])
    try runtime.execute(open)
    #expect(try runtime.execute(status)["connected"] as? Bool == false)
  }
}

@MainActor private func waitForT3(_ runtime: BrowserRuntime) async throws {
  let deadline = ContinuousClock.now + .seconds(2)
  while try runtime.execute(status)["busy"] as? Bool == true {
    try #require(ContinuousClock.now < deadline)
    await Task.yield()
  }
}

@Test @MainActor func T3HistoryIsReadOnlyOnRequestAndNeverAppearsInStatus() async throws {
  try await withRuntime { runtime, _ in
    try runtime.execute(connect)
    try await waitForT3(runtime)
    #expect(try runtime.execute(status)["loaded"] as? Bool == false)
    try runtime.execute(["browser.t3.refresh", "Docs"])
    try await waitForT3(runtime)
    let result = try runtime.execute(status)
    #expect(result["loaded"] as? Bool == true)
    #expect(result["state"] as? String == "waiting")
    #expect(try !Wire.encode(result).contains("Confidential"))
    #expect(try !Wire.encode(runtime.execute(["browser.status"])).contains("Private"))
  }
}

@Test @MainActor func T3PendingSendCapturesTheExactTabAndNeverRetries() async throws {
  try await withRuntime { runtime, client in
    try runtime.execute(connect)
    try await waitForT3(runtime)
    try runtime.execute(["browser.t3.refresh", "Docs"])
    try await waitForT3(runtime)
    let tab = try #require(runtime.session?.windows.first?.selection)
    let send = ["browser.t3.send", "Docs", tab.uuidString, "One message"]
    let result = try runtime.execute(send)
    #expect(result["accepted"] as? Bool == true)
    #expect(result["sent"] == nil)
    #expect(throws: CommandError.self) { try runtime.execute(send) }
    try runtime.execute(["browser.workspace.create", "private"])
    try runtime.execute(["browser.workspace.switch", "Docs", "private"])
    try runtime.execute(open)
    #expect(throws: CommandError.self) { try runtime.execute(send) }
    #expect(try runtime.execute(status)["delivery"] == nil)
    await Task.yield()
    try runtime.execute(["browser.workspace.switch", "Docs", "default"])
    try await waitForT3(runtime)
    #expect(try runtime.execute(status)["delivery"] as? String == "sent")
    #expect(await client.sent == [T3ThreadID(environmentID: "env", threadID: "abc")])
  }
}

@Test(arguments: [true, false]) @MainActor
func T3ReadOnlyThreadsAndMissingGrantsDenyWrites(_ readOnly: Bool) async throws {
  try await withRuntime { runtime, client in
    await client.restrictAccess(readOnly: readOnly)
    try runtime.execute(connect)
    try await waitForT3(runtime)
    try runtime.execute(["browser.t3.refresh", "Docs"])
    try await waitForT3(runtime)
    let tab = try #require(runtime.session?.windows.first?.selection)
    #expect(try runtime.execute(status)["canSend"] as? Bool == false)
    #expect(throws: CommandError.self) {
      try runtime.execute(["browser.t3.send", "Docs", tab.uuidString, "No"])
    }
    try await waitForT3(runtime)
    #expect(await client.sent.isEmpty)
  }
}
