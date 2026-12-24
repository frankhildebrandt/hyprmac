import Foundation
import QuartzCore
import TerminalWindow
import Testing

extension BackgroundSettingsTests {
  @Test @MainActor func enteringAndLeavingAProjectPreservesInkAndMetalSizing() throws {
    let plain = try settings("")
    let active = try settings(
      """
      option("background_opacity", 0.4)
      option("background_shader", "amber-clouds")
      """)
    let layers = TerminalLayers(settings: plain)
    let root = layers.root
    let text = layers.text
    let bounds = CGRect(x: 0, y: 0, width: 900, height: 560)
    layers.resize(in: bounds, pixels: CGSize(width: 1800, height: 1120), scale: 2)
    #expect(layers.shaderLayer == nil)
    layers.apply(active.background(in: nil))
    let first = try #require(layers.shaderLayer)
    #expect(first.drawableSize == bounds.size)
    #expect(first.opacity == 0.4)
    #expect(layers.text.opacity == 1)
    #expect(!layers.text.isOpaque)
    #expect(layers.root.sublayers?.last === text)
    layers.apply(BackgroundStyle(opacity: 0.9, shaderStyle: active.background(in: nil).shaderStyle))
    #expect(first === layers.shaderLayer)
    #expect(first.opacity == 0.9)
    layers.apply(plain.background(in: nil))
    #expect(layers.shaderLayer == nil)
    #expect(first.superlayer == nil)
    #expect(layers.root.sublayers?.first?.opacity == 1)
    #expect(root === layers.root && text === layers.text)
    #expect(text.drawableSize == CGSize(width: 1800, height: 1120))
  }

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
