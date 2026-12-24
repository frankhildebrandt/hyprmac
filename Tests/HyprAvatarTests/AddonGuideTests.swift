import Foundation
import HyprAvatarControl
import Testing

@testable import HyprAvatarApp

private let root = URL(filePath: #filePath).deletingLastPathComponent()
  .appending(path: "../..").standardized

/// Agents copy from the guide. The render tests run the same files.
@Test(arguments: ["Docs", "site/docs/en"])
func theAgentGuideShowsTheTestedExamples(_ docs: String) throws {
  let guide = try String(
    contentsOf: root.appending(path: docs + "/AvatarAddons.md"), encoding: .utf8)
  for file in [
    "lucky-wheel/addon.json", "lucky-wheel/main.js", "tin-robot/main.js", "gallery/addon.json",
    "gallery/main.js", "nordlicht/addon.json",
  ] {
    let example = try String(
      contentsOf: root.appending(path: "Examples/avatar-addons/" + file), encoding: .utf8)
    #expect(guide.contains("```" + (file.hasSuffix("js") ? "js" : "json") + "\n" + example + "```"))
  }
}

/// The Lua example must work once its add-ons are installed.
@MainActor @Test func theLuaExampleOfTheGuideLoads() throws {
  let guide = try String(contentsOf: root.appending(path: "Docs/AvatarAddons.md"), encoding: .utf8)
  let lua = try #require(guide.firstMatch(of: /```lua\n(?s:(.*?))```/)?.1)
  let fixture = try RuntimeFixture(config: String(lua))
  defer { fixture.close() }
  try fixture.runtime.start()
  for id in ["lucky-wheel", "tin-robot", "gallery", "nordlicht"] {
    let folder = root.appending(path: "Examples/avatar-addons/" + id).path
    try fixture.runtime.execute(["avatar.addon.install", folder])
    if !fixture.questions.isEmpty { fixture.questions.removeFirst().answer(true) }
  }
  #expect(try fixture.runtime.execute(["avatar.status"])["configError"] == nil)
  #expect(fixture.runtime.settings.shortcuts.local.count == 1)
}
