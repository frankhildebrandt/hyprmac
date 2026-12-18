import Foundation
import Testing

@Test func packagedBrowserGuideKeepsItsLuaTemplateLocalAndLinksToMatchingChapters() throws {
  let project = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .appendingPathComponent("../..").standardizedFileURL
  let files = FileManager.default
  let folder = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  try files.createDirectory(at: folder, withIntermediateDirectories: false)
  defer { try? files.removeItem(at: folder) }

  let task = Process()
  task.currentDirectoryURL = project
  task.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
  task.arguments = [
    "scripts/package-guides.py", "abc123", folder.path,
    "Examples/browser.lua", "Docs/BrowserGettingStarted.md",
  ]
  try task.run()
  task.waitUntilExit()
  try #require(task.terminationStatus == 0)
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
