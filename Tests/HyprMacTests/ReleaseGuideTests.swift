import Foundation
import Testing

/// Package the files of an app into a new folder, as the build script does.
private func packaged(_ sources: [String]) throws -> URL {
  let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
  let arguments = ["scripts/package-guides.py", "abc123", folder.path] + sources
  try #require(try run("/usr/bin/python3", arguments).status == 0)
  return folder
}

@Test func packagedBrowserGuideKeepsItsLuaTemplateLocalAndLinksToMatchingChapters() throws {
  let folder = try packaged(["Examples/browser.lua", "Docs/BrowserGettingStarted.md"])
  defer { try? FileManager.default.removeItem(at: folder) }
  let guide = try String(
    contentsOf: folder.appendingPathComponent("BrowserGettingStarted.md"), encoding: .utf8)
  let links = guide.matches(of: /\]\(([^)]+)\)/).map { String($0.1) }
  #expect(links.contains("browser.lua"))
  #expect(
    links.contains(
      "https://github.com/frankhildebrandt/hyprmac/blob/abc123/Docs/Control.md#browserbefehle"))
  #expect(links.contains("#freiwillige-lua-konfiguration"))
  #expect(links.contains("https://github.com/frankhildebrandt/hyprmac"))
  #expect(
    try Data(contentsOf: folder.appendingPathComponent("browser.lua"))
      == Data(contentsOf: project.appendingPathComponent("Examples/browser.lua")))
}

/// The chapter on talks explains Markdown, so its code contains links that are only examples.
@Test func packagedAvatarGuidesLinkToEachOtherAndKeepTheirMarkdownExamples() throws {
  let folder = try packaged(["Examples/avatar.lua", "Docs/HyprAvatar.md", "Docs/AvatarTalks.md"])
  defer { try? FileManager.default.removeItem(at: folder) }
  func text(_ name: String) throws -> String {
    try String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8)
  }
  #expect(try text("HyprAvatar.md").contains("](AvatarTalks.md#vorträge)"))
  let talks = try text("AvatarTalks.md")
  #expect(talks.contains("](HyprAvatar.md#hinweise)"))
  #expect(talks.contains("\n![](bilder/umsatz.png)\n"))
  #expect(talks.contains("`![Vorher](a.png)`"))
  #expect(talks.contains("/blob/abc123/Examples/avatar-talk.md)"))
}
