import Foundation
import HyprT3
import Testing

struct WebThreadTests {
  @Test func localLinksRequireTheExactOriginAndEnvironment() throws {
    let desktop = try #require(
      T3Desktop(origin: "http://[::1]:49152", environmentID: "é", pid: 123))
    let local = "http://[::1]:49152/%C3%A9/task%3A1"
    let thread = try #require(T3WebThread(localLink: local, on: desktop))
    #expect(thread.threadID == "task:1")
    #expect(thread.address(on: desktop) == local)
    for input in [
      local + "?prompt=x", local + "#token", local + "/next", "http://[::1]:49153/%C3%A9/id",
      "http://[::1]:49152/e%CC%81/id", "http://127.0.0.1:49152/%C3%A9/id",
      "https://app.t3.codes/%C3%A9/id", "http://[::1]:49152@evil.test/%C3%A9/id",
    ] {
      #expect(T3WebThread(localLink: input, on: desktop) == nil)
    }
  }

  @Test func aWebThreadOnlyResolvesOnItsOwnDesktopEnvironment() throws {
    let desktop = try #require(
      T3Desktop(origin: "http://127.0.0.1:62134", environmentID: "env:1", pid: 123))
    let thread = try #require(
      T3WebThread(link: "https://app.t3.codes/threads/env%3A1/a%2Fb%2Ec%253A"))
    #expect(thread.address(on: desktop) == "http://127.0.0.1:62134/env%3A1/a%2Fb%2Ec%253A")
    let other = try #require(T3WebThread(link: "t3-thread://v2/env%3A1/a"))
    #expect(other.address(on: desktop) == nil)
  }

  @Test func hostedLinkUsesDirectRouteAndDecodesEachIDOnce() throws {
    let thread = try #require(
      T3WebThread(link: "https://app.t3.codes/threads/env%3A1/task%253A%2E%21%7E%2A%27%28%29"))
    #expect(thread.environmentID == "env:1")
    #expect(thread.threadID == "task%3A.!~*'()")
    #expect(thread.path == "/env%3A1/task%253A%2E%21%7E%2A%27%28%29")
  }

  @Test func directAddressRoundTripsOpaqueIDs() throws {
    let address = "https://app.t3.codes/env%252F1/uid%3Aa%25b%2Ec"
    let thread = try #require(T3WebThread(link: address))
    #expect(thread.environmentID == "env%2F1")
    #expect(thread.threadID == "uid:a%b.c")
    #expect(thread.path == "/env%252F1/uid%3Aa%25b%2Ec")
    #expect(T3WebThread(link: "https://app.t3.codes" + thread.path) == thread)
  }

  @Test func delegatedV2IdentityKeepsItsOwnEscapes() throws {
    let child = String(repeating: "delegate%3Aabc%2F", count: 300)
    let thread = try #require(T3WebThread(link: "t3-thread://v2/env%3A1/task:\(child)"))
    #expect(thread.threadID == "task:" + child)
    #expect(thread.environmentID == "env%3A1")
    let encoded = String(repeating: "delegate%253Aabc%252F", count: 300)
    #expect(thread.path == "/env%253A1/task%3A" + encoded)
    #expect(T3WebThread(link: "https://app.t3.codes" + thread.path) == thread)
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
    "t3-thread://v2/settings/general", "t3-thread://v1/t", "t3-thread://v2/e/t?prompt=x",
    "t3-thread://v2/e/t#fragment",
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
  }

  @Test func hostedDelegationKeepsAnEmbeddedSlashInsideOneSegment() throws {
    let thread = try #require(
      T3WebThread(link: "https://app.t3.codes/threads/env%2E1/thread%3Adelegated%2Fmcp%253A1%2E"))
    #expect(thread.threadID == "thread:delegated/mcp%3A1.")
    #expect(thread.path == "/env%2E1/thread%3Adelegated%2Fmcp%253A1%2E")
    #expect(T3WebThread(link: "https://app.t3.codes" + thread.path) == thread)
  }

  @Test func unicodeIDsRetainTheirExactUTF8() throws {
    let composed = try #require(T3WebThread(link: "https://app.t3.codes/threads/%C3%A4/%C3%A9"))
    let decomposed = try #require(T3WebThread(link: "https://app.t3.codes/%C3%A4/e%CC%81"))
    #expect(composed.path == "/%C3%A4/%C3%A9")
    #expect(decomposed.threadID.utf8.elementsEqual([101, 204, 129]))
    #expect(decomposed.path == "/%C3%A4/e%CC%81")
    #expect(Set([composed, decomposed]).count == 2)
  }

  @Test func browserLimitAppliesAfterEscaping() throws {
    let desktop = try #require(
      T3Desktop(origin: "http://127.0.0.1:62134", environmentID: "env", pid: 123))
    let prefix = "http://127.0.0.1:62134/env/"
    let id = String(repeating: ":", count: (16_384 - prefix.utf8.count) / 3)
    let link = "t3-thread://v2/env/" + id
    let padding = String(repeating: "x", count: 16_384 - prefix.utf8.count - id.utf8.count * 3)
    let thread = try #require(T3WebThread(link: link + padding))
    let address = try #require(thread.address(on: desktop))
    #expect(address.utf8.count == 16_384)
    #expect(T3WebThread(link: link + padding + "x")?.address(on: desktop) == nil)
    #expect(T3WebThread(localLink: address + "x", on: desktop) == nil)
  }

  @Test(arguments: [
    "env/task.", ".env/task", "env/one%2F..%2Ftwo", "env/%2Ftask", "env/a%2F%2Fb",
    "env/task#fragment", "env/t%3Fprompt%3Dgo", "env/%E2%80%AE", "env/%C2%85",
  ])
  func rejectsAmbiguousHostedPaths(_ path: String) {
    #expect(T3WebThread(link: "https://app.t3.codes/threads/" + path) == nil)
  }

  @Test func encodedHashStaysInsideTheThreadID() throws {
    let thread = try #require(
      T3WebThread(link: "https://app.t3.codes/threads/env/project%26query%23x"))
    #expect(thread.threadID == "project&query#x")
    #expect(thread.path == "/env/project%26query%23x")
    #expect(T3WebThread(link: "https://app.t3.codes" + thread.path) == thread)
    let components = try #require(URLComponents(string: thread.path))
    #expect(components.query == nil)
    #expect(components.fragment == nil)
  }

  @Test func v2KeepsEverythingAfterTheEnvironmentAsOneOpaqueThreadID() throws {
    let thread = try #require(
      T3WebThread(link: "t3-thread://v2/env.1/thread:delegated/mcp%3A1."))
    #expect(thread.threadID == "thread:delegated/mcp%3A1.")
    #expect(thread.path == "/env%2E1/thread%3Adelegated%2Fmcp%253A1%2E")
    #expect(T3WebThread(link: "https://app.t3.codes" + thread.path) == thread)
    #expect(T3WebThread(link: "t3-thread://v2/env/child/../task") == nil)
    #expect(T3WebThread(link: "t3-thread://v2/env/child//task") == nil)
  }
}
