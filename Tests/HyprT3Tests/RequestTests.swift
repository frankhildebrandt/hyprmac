import Foundation
import HyprT3
import Testing

private let project = T3ProjectID(projectID: "p")
private let thread = T3ThreadID(environmentID: "env:%", threadID: "t")

@Test func explicitLaunchAttemptsKeepTheSameRequestID() async throws {
  let requestID = UUID()
  let fixture = try await Fixture(write: true) { name, args in
    #expect(name == "t3_thread_launch")
    #expect(args["clientRequestId"] as? String == requestID.uuidString)
    return ["structuredContent": ["projectId": "p", "threadId": "t"]]
  }
  let client: any T3Client = try fixture.client()
  _ = try await client.connect()
  for _ in 0..<2 {
    let result = try await client.launch("Test", in: project, clientRequestID: requestID)
    #expect(result == T3ThreadID(environmentID: nil, threadID: "t"))
  }
}

@Test func explicitSendKeepsItsRequestID() async throws {
  let requestID = UUID()
  let fixture = try await Fixture(write: true) { name, args in
    if name == "t3_thread_read" {
      return [
        "structuredContent": ["thread": ["threadId": "t", "title": "Test", "status": "idle"]]
      ]
    }
    #expect(name == "t3_thread_send")
    #expect(args["clientRequestId"] as? String == requestID.uuidString)
    return ["structuredContent": ["threadId": "t", "delivery": "started"]]
  }
  let client: any T3Client = try fixture.client()
  _ = try await client.connect()
  try await client.send("Test", to: thread, clientRequestID: requestID)
}

@Test func lookupOnlyUsesTheAdvertisedRequestFilter() async throws {
  let requestID = UUID()
  let fixture = try await Fixture(failure: .supportsLookup) { name, args in
    #expect(name == "t3_thread_list")
    #expect(args["projectId"] as? String == "p")
    #expect(args["environmentId"] == nil)
    #expect(args["clientRequestId"] as? String == requestID.uuidString)
    return ["structuredContent": ["threads": [["threadId": "t", "projectId": "p"]]]]
  }
  let client: any T3Client = try fixture.client()
  _ = try await client.connect()
  let result = try await client.lookupLaunch(clientRequestID: requestID, in: project)
  #expect(result == .found(.init(environmentID: nil, threadID: "t")))
}

@Test func noLookupWhenTheServerLacksTheFilter() async throws {
  let fixture = try await Fixture()
  let client = try fixture.client()
  _ = try await client.connect()
  let result = try await client.lookupLaunch(clientRequestID: UUID(), in: project)
  #expect(result == .unsupported)
  #expect(!fixture.calls.withLock { $0.contains("tools/call") })
}

@Test func anEmptyLookupDoesNotDisproveAnInFlightLaunch() async throws {
  let fixture = try await Fixture(failure: .supportsLookup) { _, _ in
    ["structuredContent": ["threads": []]]
  }
  let client = try fixture.client()
  _ = try await client.connect()
  let result = try await client.lookupLaunch(clientRequestID: UUID(), in: project)
  #expect(result == .pendingOrUnknown)
}

@Test func interruptedSendReportsTheIDItActuallySubmitted() async throws {
  let fixture = try await Fixture(write: true, failure: .pauseWrite) { _, _ in
    ["structuredContent": ["thread": ["threadId": "t", "title": "Test", "status": "idle"]]]
  }
  let client = try fixture.client()
  _ = try await client.connect()
  let id = UUID()
  let task = Task { try await client.send("Test", to: thread, clientRequestID: id) }
  defer { task.cancel() }
  try await fixture.waitForCall(id.uuidString)
  await client.disconnect()
  await #expect(throws: T3Error.unconfirmed(clientRequestID: id)) { try await task.value }
}

@Test func cancellationDuringPreflightPreventsDispatch() async throws {
  let fixture = try await Fixture(write: true, failure: .pausePreflight)
  let client = try fixture.client()
  _ = try await client.connect()
  let task = Task { try await client.send("Test", to: thread, clientRequestID: UUID()) }
  defer { task.cancel() }
  try await fixture.waitForCall("preflight")
  task.cancel()
  await #expect(throws: CancellationError.self) { try await task.value }
  #expect(fixture.calls.withLock { $0.filter { $0 == "tools/call" }.count } == 1)
}
