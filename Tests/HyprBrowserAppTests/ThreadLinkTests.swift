import HyprBrowserControl
import HyprT3
import Testing

/// One link can open natively or in the web app, so both parsers must agree on it.
/// Only the web app also refuses names that collide with its own routes.
@Test(arguments: [
  ("env/thread", true), ("env:one/thread:task:command%3Amcp", true),
  ("env.1/thread:delegated/mcp%3A1.", true), ("env/child/task", true),
  ("env", false), ("env/", false), ("/thread", false), ("../thread", false), ("env/..", false),
  ("env/child/../task", false), ("env/child//task", false), ("env/child/", false),
  ("env/a%", false), ("env/a b", false), ("env/t?prompt=x", false), ("env/t#fragment", false),
])
func nativeAndWebThreadsAcceptTheSameLinks(_ path: String, _ valid: Bool) {
  let link = "t3-thread://v2/" + path
  #expect(((try? ThreadLink.parse(link)) != nil) == valid)
  #expect((T3WebThread(link: link) != nil) == valid)
}

@Test func aSlashBelongsToTheOpaqueThreadID() throws {
  let link = try ThreadLink.parse("t3-thread://v2/env.1/thread:delegated/mcp%3A1.")
  #expect(link.environment == "env.1")
  #expect(link.thread == "thread:delegated/mcp%3A1.")
}
