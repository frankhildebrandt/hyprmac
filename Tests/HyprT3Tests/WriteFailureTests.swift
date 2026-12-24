import Foundation
import HyprT3
import Testing

private let project = T3ProjectID(projectID: "p")
private let thread = T3ThreadID(environmentID: "env:%", threadID: "t")

@Test(arguments: [
  "Synthetic rejection",
  #"{"_tag":"OrchestratorMcpFailure","code":"orchestration_error","message":"Synthetic"}"#,
  #"{"_tag":"OrchestratorMcpFailure","code":"unknown","message":"Synthetic"}"#,
])
func uncertainToolFailurePreservesTheLaunchID(_ text: String) async throws {
  let fixture = try await Fixture(write: true) { _, _ in
    ["isError": true, "content": [["type": "text", "text": text]]]
  }
  let client = try fixture.client()
  _ = try await client.connect()
  let id = UUID()
  await #expect(throws: T3Error.unconfirmed(clientRequestID: id)) {
    _ = try await client.launch("Hi", in: project, clientRequestID: id)
  }
}

@Test(arguments: ["invalid_request", "capability_denied"])
func aRecognizedPreExecutionFailureRejectsTheWrite(_ code: String) async throws {
  let fixture = try await Fixture(write: true) { _, _ in
    let text = #"{"_tag":"OrchestratorMcpFailure","code":"\#(code)","message":"Synthetic"}"#
    return ["isError": true, "content": [["type": "text", "text": text]]]
  }
  let client = try fixture.client()
  _ = try await client.connect()
  await #expect(throws: T3Error.requestFailed) {
    _ = try await client.launch("Hi", in: project, clientRequestID: UUID())
  }
}

@Test(arguments: [Fixture.Failure.redirect, .lostReply, .gatewayTimeout, .internalError])
func anAmbiguousResultIsUnconfirmedAndNeitherFollowedNorRetried(_ failure: Fixture.Failure)
  async throws
{
  let fixture = try await Fixture(write: true, failure: failure)
  let client = try fixture.client()
  _ = try await client.connect()
  let id = UUID()
  await #expect(throws: T3Error.unconfirmed(clientRequestID: id)) {
    _ = try await client.launch("Hi", in: project, clientRequestID: id)
  }
  #expect(fixture.calls.withLock { $0.filter { $0 == "tools/call" }.count } == 1)
}

@Test(arguments: [true, false])
func onlyFailuresAfterSendPreflightCarryTheWriteID(preflight: Bool) async throws {
  let fixture = try await Fixture(write: true) { name, _ in
    if !preflight && name == "t3_thread_read" {
      return [
        "structuredContent": ["thread": ["threadId": "t", "title": "Test", "status": "idle"]]
      ]
    }
    let text =
      #"{"_tag":"OrchestratorMcpFailure","code":"orchestration_error","message":"Synthetic"}"#
    return ["isError": true, "content": [["type": "text", "text": text]]]
  }
  let client = try fixture.client()
  _ = try await client.connect()
  let id = UUID()
  let expected = preflight ? T3Error.requestFailed : .unconfirmed(clientRequestID: id)
  await #expect(throws: expected) {
    try await client.send("Hi", to: thread, clientRequestID: id)
  }
  #expect(fixture.calls.withLock { $0.filter { $0 == "tools/call" }.count } == (preflight ? 1 : 2))
}

@Test func malformedFailureMarkerCannotConfirmAWrite() async throws {
  let fixture = try await Fixture(write: true) { _, _ in
    ["isError": "true", "structuredContent": ["projectId": "p", "threadId": "t"]]
  }
  let client = try fixture.client()
  _ = try await client.connect()
  let id = UUID()
  await #expect(throws: T3Error.unconfirmed(clientRequestID: id)) {
    _ = try await client.launch("Hi", in: project, clientRequestID: id)
  }
}

@Test func anUnknownDeliveryCannotCountAsAReceipt() async throws {
  let fixture = try await Fixture(write: true) { name, _ in
    if name == "t3_thread_read" {
      return [
        "structuredContent": ["thread": ["threadId": "t", "title": "Test", "status": "idle"]]
      ]
    }
    return ["structuredContent": ["threadId": "t", "delivery": "unknown"]]
  }
  let client = try fixture.client()
  _ = try await client.connect()
  let id = UUID()
  await #expect(throws: T3Error.unconfirmed(clientRequestID: id)) {
    try await client.send("Hi", to: thread, clientRequestID: id)
  }
}
