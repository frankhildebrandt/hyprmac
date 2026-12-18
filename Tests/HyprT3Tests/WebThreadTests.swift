import HyprT3
import Testing

struct WebThreadTests {
  @Test func hostedLinkUsesDirectRouteAndDecodesEachIDOnce() throws {
    let thread = try #require(
      T3WebThread(link: "https://app.t3.codes/threads/env%3A1/task%253A%2E%21%7E%2A%27%28%29"))
    #expect(thread.environmentID == "env:1")
    #expect(thread.threadID == "task%3A.!~*'()")
    #expect(thread.address == "https://app.t3.codes/env%3A1/task%253A%2E%21%7E%2A%27%28%29")
  }

  @Test func directAddressRoundTripsOpaqueIDs() throws {
    let address = "https://app.t3.codes/env%252F1/uid%3Aa%25b%2Ec"
    let thread = try #require(T3WebThread(link: address))
    #expect(thread.environmentID == "env%2F1")
    #expect(thread.threadID == "uid:a%b.c")
    #expect(thread.address == address)
    #expect(T3WebThread(link: thread.address) == thread)
  }

  @Test func delegatedV2IdentityKeepsItsOwnEscapes() throws {
    let child = String(repeating: "delegate%3Aabc%2F", count: 300)
    let thread = try #require(T3WebThread(link: "t3-thread://v2/env%3A1/task:\(child)"))
    #expect(thread.threadID == "task:" + child)
    #expect(thread.environmentID == "env%3A1")
    let encoded = String(repeating: "delegate%253Aabc%252F", count: 300)
    #expect(thread.address == "https://app.t3.codes/env%253A1/task%3A" + encoded)
    #expect(T3WebThread(link: thread.address) == thread)
  }

  @Test(arguments: [
    "http://app.t3.codes/e/t", "https://app.t3.codes.evil.test/e/t",
    "https://user:pass@app.t3.codes/e/t", "https://app.t3.codes:443/e/t",
    "https://app.t3.codes@evil.test/e/t", "https://app.t3.codes/threads/e/t?prompt=run",
    "https://app.t3.codes/e/t#", "https://app.t3.codes/e/t/extra", "https://app.t3.codes//t",
    "https://app.t3.codes/e/", "https://app.t3.codes/e/%zz", "https://app.t3.codes/e/%FF",
    "https://app.t3.codes/e/a b", "https://app.t3.codes/e/a%00b", "https://app.t3.codes/e/%0A",
    "https://app.t3.codes/./t", "https://app.t3.codes/e/%2E.", "https://app.t3.codes/e/..%2Ft",
    "https://app.t3.codes/threads/e/%5C", "https://app.t3.codes/e/%3Fprompt%3Dx",
    "t3-thread://v1/t", "t3-thread://v2/e/t?prompt=x", "t3-thread://v2/e/t#fragment",
    "t3-thread://v2/e/..", "t3-thread://v2/e/a%", "[title](t3-thread://v2/e/t)",
  ])
  func rejectsInvalidThreadLinks(_ link: String) {
    #expect(T3WebThread(link: link) == nil)
  }

  @Test(arguments: [
    "api", "assets", "attachments", "draft", "mcp", "oauth", "projects", "settings",
    "threads", "linked", "new", "issues", "workflows", "usage", "pull-requests", "welcome",
    "pair", "guest", "connect", "connect-agent", "approve-agent", "Settings", "%61pi",
  ])
  func rejectsRoutesThatWouldCollideWithTheWebApp(_ route: String) {
    #expect(T3WebThread(link: "https://app.t3.codes/\(route)/x") == nil)
    #expect(T3WebThread(link: "https://app.t3.codes/threads/\(route)/x") == nil)
    #expect(T3WebThread(link: "t3-thread://v2/settings/general") == nil)
  }
}
