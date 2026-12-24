import Foundation
import Testing

@testable import HyprMacKit

private let project = URL(filePath: #filePath).deletingLastPathComponent()
  .deletingLastPathComponent().deletingLastPathComponent()

/// The app takes its version from the same file, so the two cannot drift apart.
@Test func theHandshakeReportsTheVersionOfTheApp() throws {
  let source = "Sources/HyprMacKit/Version.xcconfig"
  let settings = try String(contentsOf: project.appending(path: source), encoding: .utf8)
  let version = try #require(settings.firstMatch(of: /MARKETING_VERSION = (\d+\.\d+\.\d+)/)?.1)
  let line = RPC.reply(#"{"jsonrpc":"2.0","id":1,"method":"initialize"}"#, mcp: true) { _ in [:] }
  let result = try #require(try RPC.decode(line ?? "")["result"] as? Object)
  let info = try #require(result["serverInfo"] as? Object)
  #expect(info["version"] as? String == String(version))

  let specification = try String(
    contentsOf: project.appending(path: "project.yml"), encoding: .utf8)
  let app = try #require(specification.components(separatedBy: "\n  HyprMac:\n").last)
  #expect(app.contains("Release: " + source))
  #expect(app.contains("Debug: " + source))
  #expect(!app.contains("MARKETING_VERSION"))
}
