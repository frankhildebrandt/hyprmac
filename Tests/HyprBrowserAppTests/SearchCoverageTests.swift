import HyprBrowserApp
import HyprIPC
import HyprT3
import Testing

@Test(arguments: [
  ([nil] as [Int?], false), ([2, nil], false), ([1, 2, 3, 4, 5, 6, 7, 8, 9, nil], false),
  ([0], true), ([3, 3], true), ([3, 2], true), ([1, 2, 3, 4, 5, 6, 7, 8, 9, 10], true),
])
@MainActor func searchCoverageReportsTruncation(cursors: [Int?], partial: Bool) async throws {
  try await withRuntime { runtime, client in
    await client.supplySearchPages(cursors.map { .init(items: [], nextCursor: $0) })
    try runtime.execute(["browser.t3.connect", "Docs", "https://server.example/mcp"])
    try await waitForT3(runtime)
    let search = ["browser.t3.search", "Docs", "@t3"]
    let deadline = ContinuousClock.now + .seconds(2)
    var response = try runtime.execute(search)
    while response["state"] as? String == "loading" {
      try #require(ContinuousClock.now < deadline)
      await Task.yield()
      response = try runtime.execute(search)
    }
    #expect(response["state"] as? String == "ready")
    #expect(response["partial"] as? Bool == partial)
    #expect(await client.summaryCursors == [nil] + cursors.dropLast())
    #expect((response["threads"] as? [Message])?.isEmpty == true)
  }
}
