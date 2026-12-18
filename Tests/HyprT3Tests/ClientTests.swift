import Foundation
import HyprT3
import Testing

@Test func opaqueThreadIdentitySurvivesPersistence() throws {
  let id = T3ThreadID(environmentID: "a:b%3A", threadID: "c:%")
  let data = try JSONEncoder().encode(id)
  #expect(try JSONDecoder().decode(T3ThreadID.self, from: data) == id)
  #expect(id != T3ThreadID(environmentID: "a", threadID: "b%3A:c:%"))
}

@Test(arguments: [
  "http://example.org/mcp", "http://localhost.evil.org/mcp", "https://a:b@example.org/mcp",
  "https://example.org/mcp?token=x", "https://example.org/mcp#fragment", "https://example.org/",
])
func rejectsUnsafeEndpoints(_ address: String) throws {
  let endpoint = try #require(URL(string: address))
  #expect(throws: T3Error.invalidEndpoint) {
    _ = try T3MCPClient(endpoint: endpoint, profileID: UUID()) { _ in false }
  }
}

@Test func connectHonorsReadOnlyGrantDespiteAdvertisedWrites() async throws {
  let fixture = try await Fixture()
  let client = try fixture.client()
  let capabilities = try await client.connect()
  #expect(capabilities == T3Capabilities(canSend: false, canLaunch: false))
  #expect(
    fixture.calls.withLock { $0 } == ["initialize", "notifications/initialized", "tools/list"])
}

@Test func projectsUseTheSuppliedCursor() async throws {
  let fixture = try await Fixture { name, args in
    #expect(name == "t3_project_list")
    #expect(args["cursor"] as? Int == 2)
    return ["structuredContent": ["projects": [["id": "p:%", "title": "App"]], "nextCursor": 3]]
  }
  let client = try fixture.client()
  _ = try await client.connect()
  let page = try await client.projects(cursor: 2)
  #expect(page.items == [T3Project(id: .init(environmentID: nil, projectID: "p:%"), title: "App")])
  #expect(page.nextCursor == 3)
}

@Test func linkedThreadListIncludesReadOnlySubagents() async throws {
  let fixture = try await Fixture { name, args in
    #expect(name == "t3_thread_list")
    #expect(args["environmentId"] as? String == "env:%")
    #expect(args["projectId"] as? String == "p:%")
    #expect(args["includeSubagents"] as? Bool == true)
    #expect(args["cursor"] as? Int == 3)
    let text =
      #"{"threads":[{"threadId":"t%:","title":"Sub","status":"running","readOnly":true}],"nextCursor":4}"#
    return ["content": [["type": "text", "text": text]]]
  }
  let client = try fixture.client()
  _ = try await client.connect()
  let page = try await client.threads(
    project: .init(environmentID: "env:%", projectID: "p:%"), cursor: 3)
  let id = T3ThreadID(environmentID: "env:%", threadID: "t%:")
  #expect(page.items == [T3Thread(id: id, title: "Sub", status: "running", readOnly: true)])
  #expect(page.nextCursor == 4)
}

@Test func historyCompletesLongRepliesAndCarriesEarlierPosition() async throws {
  let fixture = try await Fixture { name, args in
    #expect(name == "t3_thread_read")
    #expect(args["threadId"] as? String == "t%:")
    #expect(args["environmentId"] as? String == "env:%")
    let info = ["threadId": "t%:", "title": "Test", "status": "waiting"]
    var item: Object = ["position": 8, "itemId": "i", "type": "assistant_message"]
    if let offset = args["textOffset"] as? Int {
      #expect(offset == 4)
      #expect(args["itemId"] as? String == "i")
      #expect(args["beforePosition"] == nil)
      item["text"] = "there"
      item["textTruncated"] = false
      return ["structuredContent": ["thread": info, "items": [item]]]
    }
    #expect(args["beforePosition"] as? Int == 9)
    item["text"] = "Hi! "
    item["textTruncated"] = true
    item["nextTextOffset"] = 4
    let question: Object = [
      "position": 7, "itemId": "q", "type": "user_message", "text": "Hello", "textTruncated": false,
    ]
    return [
      "structuredContent": ["thread": info, "items": [item, question], "earlierPosition": 7]
    ]
  }
  let client = try fixture.client()
  _ = try await client.connect()
  let id = T3ThreadID(environmentID: "env:%", threadID: "t%:")
  let history = try await client.read(id, before: 9)
  #expect(history.earlierPosition == 7)
  #expect(history.thread == T3Thread(id: id, title: "Test", status: "waiting", readOnly: false))
  #expect(
    history.messages == [
      .init(position: 7, role: "user", text: "Hello"),
      .init(position: 8, role: "assistant", text: "Hi! there"),
    ])
}

@Test func noWritesUnderReadOnlyGrant() async throws {
  let fixture = try await Fixture()
  let client = try fixture.client()
  _ = try await client.connect()
  await #expect(throws: T3Error.forbidden) {
    try await client.send("Test", to: .init(environmentID: nil, threadID: "t"))
  }
  await #expect(throws: T3Error.forbidden) {
    _ = try await client.launch("Test", in: .init(environmentID: nil, projectID: "p"))
  }
  #expect(!fixture.calls.withLock { $0.contains("tools/call") })
}

@Test func sendsOnceOnlyToWritableThreads() async throws {
  let fixture = try await Fixture(write: true) { name, args in
    #expect(args["environmentId"] as? String == "env:%")
    let target = try #require(args["threadId"] as? String)
    if name == "t3_thread_read" {
      let thread: Object = [
        "threadId": target, "title": "Test", "status": "idle", "readOnly": target == "sub",
      ]
      return ["structuredContent": ["thread": thread]]
    }
    #expect(name == "t3_thread_send")
    #expect(target == "t%:")
    #expect(args["message"] as? String == "Hello")
    #expect(args["runtimeMode"] == nil)
    return ["structuredContent": ["threadId": target, "delivery": "started"]]
  }
  let client = try fixture.client()
  let permissions = try await client.connect()
  #expect(permissions.canSend)
  await #expect(throws: T3Error.forbidden) {
    try await client.send("Test", to: .init(environmentID: "env:%", threadID: "sub"))
  }
  try await client.send("Hello", to: .init(environmentID: "env:%", threadID: "t%:"))
  #expect(fixture.calls.withLock { $0.filter { $0 == "tools/call" }.count } == 3)
}

@Test func launchesInExplicitProjectWithoutEscalatingPrivileges() async throws {
  let fixture = try await Fixture(write: true) { name, args in
    #expect(name == "t3_thread_launch")
    #expect(args["projectId"] as? String == "p:%")
    #expect(args["environmentId"] as? String == "env:%")
    #expect(args["message"] as? String == "\n  Fix the parser  \nKeep the API.")
    #expect(args["title"] as? String == "Fix the parser")
    #expect(args["clientRequestId"] as? String != nil)
    #expect(args["runtimeMode"] == nil)
    return ["structuredContent": ["threadId": "t%:", "projectId": "p:%"]]
  }
  let client = try fixture.client()
  _ = try await client.connect()
  let id = try await client.launch(
    "\n  Fix the parser  \nKeep the API.", in: .init(environmentID: "env:%", projectID: "p:%"))
  #expect(id == T3ThreadID(environmentID: "env:%", threadID: "t%:"))
}

@Test func streamDeliversMatchingRPCReply() async throws {
  let fixture = try await Fixture(stream: true) { _, _ in
    ["structuredContent": ["projects": []]]
  }
  let client = try fixture.client()
  _ = try await client.connect()
  let page = try await client.projects(cursor: nil)
  #expect(page.items.isEmpty)
}
@Test func externalInputsKeepTheirMCPSourceWithoutAnInventedSender() async throws {
  let fixture = try await Fixture { _, _ in
    let item: Object = [
      "position": 2, "itemId": "external", "type": "user_message", "text": "Hi",
      "createdBy": "agent", "creationSource": "mcp", "textTruncated": false,
    ]
    let thread = ["threadId": "t", "title": "Test", "status": "idle"]
    return ["structuredContent": ["thread": thread, "items": [item]]]
  }
  let client = try fixture.client()
  _ = try await client.connect()
  let page = try await client.read(.init(environmentID: nil, threadID: "t"), before: nil)
  let message = try #require(page.messages.first)
  #expect(message.creationSource == "mcp")
  #expect(message.role == "user")
  #expect(message.createdBy == "agent")
  #expect(message.senderThreadID == nil)
}

@Test func agentInstructionsKeepTheirUserRoleAndOrigin() async throws {
  let fixture = try await Fixture { _, _ in
    let item: Object = [
      "position": 3, "itemId": "i", "type": "user_message", "text": "Test",
      "createdBy": "agent", "senderThreadId": "parent:%", "textTruncated": false,
    ]
    let thread = ["threadId": "t", "title": "Test", "status": "idle"]
    return ["structuredContent": ["thread": thread, "items": [item]]]
  }
  let client = try fixture.client()
  _ = try await client.connect()
  let page = try await client.read(.init(environmentID: nil, threadID: "t"), before: nil)
  #expect(
    page.messages == [
      T3Message(
        position: 3, role: "user", text: "Test", createdBy: "agent", senderThreadID: "parent:%")
    ])
}
