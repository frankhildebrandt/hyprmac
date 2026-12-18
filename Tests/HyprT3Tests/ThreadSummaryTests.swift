import HyprT3
import Testing

@Test func threadSummariesPageAcrossProjectsWithReadAccess() async throws {
  let fixture = try await Fixture { name, args in
    #expect(name == "t3_thread_list")
    #expect(Set(args.keys) == ["allProjects", "includeSubagents", "limit", "cursor"])
    #expect(args["allProjects"] as? Bool == true)
    #expect(args["includeSubagents"] as? Bool == true)
    #expect(args["limit"] as? Int == 100)
    #expect(args["cursor"] as? Int == 12)
    let row = [
      "projectId": "p:%", "title": "Build", "threadId": "task%3A1",
      "link": "https://app.t3.codes/threads/env/task%253A1",
    ]
    return ["structuredContent": ["threads": [row], "nextCursor": 13]]
  }
  let client: any T3Client = try fixture.client()
  _ = try await client.connect()
  let page = try await client.threadSummaries(cursor: 12)
  let thread = try #require(T3WebThread(link: "t3-thread://v2/env/task%3A1"))
  #expect(page.items == [T3ThreadSummary(thread: thread, projectID: "p:%", title: "Build")])
  #expect(page.nextCursor == 13)
  #expect(!page.hasOmissions)
}

@Test func threadSummariesSkipUnverifiedLinksAndPreserveCursor() async throws {
  let fixture = try await Fixture { _, args in
    #expect(args["cursor"] == nil)
    let row = ["projectId": "p", "title": "Build", "threadId": "task%3A1"]
    let links = [
      "https://example.org/threads/env/task%253A1",
      "https://app.t3.codes/threads/env/task%3A1",
      "https://app.t3.codes/settings/task%253A1",
      "[Build](t3-thread://v2/env/task%3A1)",
    ]
    let rows = [row] + links.map { link in row.merging(["link": link]) { _, new in new } }
    return ["structuredContent": ["threads": rows, "nextCursor": 5]]
  }
  let client = try fixture.client()
  _ = try await client.connect()
  let page = try await client.threadSummaries(cursor: nil)
  #expect(page.items.isEmpty)
  #expect(page.nextCursor == 5)
  #expect(page.hasOmissions)
}

@Test func threadSummariesKeepValidNeighborsOfMalformedLinks() async throws {
  let fixture = try await Fixture { _, _ in
    let text = """
      {"threads":[
        {"projectId":"a","threadId":"id","title":"Invalid","link":42},
        {"projectId":"b","threadId":"id","title":"Valid","link":"https://app.t3.codes/env/id"}
      ],"nextCursor":null}
      """
    return ["content": [["type": "text", "text": text]]]
  }
  let client = try fixture.client()
  _ = try await client.connect()
  let page = try await client.threadSummaries(cursor: nil)
  let thread = try #require(T3WebThread(link: "https://app.t3.codes/env/id"))
  #expect(
    page
      == T3Page(
        items: [.init(thread: thread, projectID: "b", title: "Valid")],
        nextCursor: nil, hasOmissions: true))
}

@Test func threadSummariesRequireByteIdenticalThreadIDs() async throws {
  let fixture = try await Fixture { _, _ in
    let row = [
      "projectId": "p", "title": "Build", "threadId": "é",
      "link": "https://app.t3.codes/threads/env/e%CC%81",
    ]
    return ["structuredContent": ["threads": [row]]]
  }
  let client = try fixture.client()
  _ = try await client.connect()
  let page = try await client.threadSummaries(cursor: nil)
  #expect(page.items.isEmpty)
}
