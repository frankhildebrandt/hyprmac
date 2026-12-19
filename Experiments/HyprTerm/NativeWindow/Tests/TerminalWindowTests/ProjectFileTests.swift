import Foundation
import TerminalWindow
import Testing

extension BackgroundSettingsTests {
  @Test func aLocalFileInheritsTheFolderRuleBeforeTheGlobalDefaults() throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let folder = root.appending(path: "App")
    let link = root.appending(path: "shortcut")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: folder)
    let file = folder.appending(path: ".hyprterm.lua")
    try "option('background_shader_opacity', 0.25)".write(
      to: file, atomically: true, encoding: .utf8)
    let config = try settings(
      """
      option("background_opacity", 0.8)
      project("\(link.path)", { background_opacity = 0.7, background_shader = "green-clouds" })
      """)
    let style = config.background(in: folder)
    #expect(style.opacity == 0.7)
    #expect(style.shaderStyle == ShaderStyle(shader: .greenClouds, opacity: 0.25))
    #expect(config.background(in: link) == style)
    try FileManager.default.removeItem(at: file)
    #expect(config.background(in: folder).shaderStyle.opacity == 1)
  }

  @Test func theNearestProjectFileOverridesOnlyItsOwnBackgroundValues() throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let inner = root.appending(path: "App")
    let sources = inner.appending(path: "Sources")
    try FileManager.default.createDirectory(at: sources, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    try """
    option("background_shader", "red-clouds")
    option("background_opacity", 0.9)
    """.write(to: root.appending(path: ".hyprterm.lua"), atomically: true, encoding: .utf8)
    try """
    -- Applies even when opened from a subdirectory.
    option('background_shader', 'turquoise-clouds')
    option("background_opacity", 0.45)  -- more transparent
    """.write(to: inner.appending(path: ".hyprterm.lua"), atomically: true, encoding: .utf8)
    let config = try settings(
      """
      option("background_opacity", 0.8)
      option("background_shader", "hot-pink-clouds")
      option("background_shader_opacity", 0.6)
      """)
    let style = config.background(in: sources)
    #expect(style.opacity == 0.45)
    #expect(style.shaderStyle == ShaderStyle(shader: .turquoiseClouds, opacity: 0.6))
    #expect(config.background(in: root).shaderStyle.shader == .redClouds)
    #expect(config.background(in: root).opacity == 0.9)
    #expect(config.background(in: nil).opacity == 0.8)
    #expect(config.background(in: nil).shaderStyle.shader == .hotPinkClouds)
  }
}
