import HyprBrowserApp
import HyprIPC
import HyprT3
import Testing

@Test @MainActor func theLocalIndexOmitsThreadsFromOtherEnvironments() async throws {
  try await withRuntime { runtime, client in
    let local = try #require(T3WebThread(link: "t3-thread://v2/env/abc"))
    let foreign = try #require(T3WebThread(link: "https://app.t3.codes/other/abc"))
    let page = T3Page(
      items: [
        T3ThreadSummary(thread: foreign, projectID: "work", title: "Foreign"),
        T3ThreadSummary(thread: local, projectID: "work", title: "Local"),
      ], nextCursor: nil)
    await client.supplySearchPages([page])
    try await runtime.perform(connectForSearch)
    try await waitForT3(runtime)
    let response = try await searchResponse(runtime)
    let matches = try #require(response["threads"] as? [Message])
    #expect(matches.compactMap { $0["title"] as? String } == ["Local"])
    #expect(response["partial"] as? Bool == true)
  }
}

@Test(arguments: [
  ([nil] as [Int?], false), ([2, nil], false), ([1, 2, 3, 4, 5, 6, 7, 8, 9, nil], false),
  ([0], true), ([3, 3], true), ([3, 2], true), ([1, 2, 3, 4, 5, 6, 7, 8, 9, 10], true),
])
@MainActor func searchCoverageReportsTruncation(cursors: [Int?], partial: Bool) async throws {
  try await withRuntime { runtime, client in
    await client.supplySearchPages(cursors.map { .init(items: [], nextCursor: $0) })
    try await runtime.perform(connectForSearch)
    try await waitForT3(runtime)
    let response = try await searchResponse(runtime)
    #expect(response["state"] as? String == "ready")
    #expect(response["partial"] as? Bool == partial)
    #expect(await client.summaryCursors == [nil] + cursors.dropLast())
    #expect((response["threads"] as? [Message])?.isEmpty == true)
  }
}
