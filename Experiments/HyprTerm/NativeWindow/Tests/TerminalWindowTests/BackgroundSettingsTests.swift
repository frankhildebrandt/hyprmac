import Foundation
import QuartzCore
import TerminalWindow
import Testing

@Suite(
  .enabled(if: FileManager.default.isExecutableFile(atPath: "/opt/homebrew/opt/luajit/bin/luajit")))
struct BackgroundSettingsTests {
  func settings(_ options: String) throws -> WindowSettings {
    let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: file) }
    let source = """
      bind("cmd+w", "app.close_terminal")
      option("language", "de")
      \(options)
      """
    try source.write(to: file, atomically: true, encoding: .utf8)
    return WindowSettings(config: file)
  }

  @Test func opacityIsIndependentOfTheLocalCloseShortcut() throws {
    let style = try settings(#"option("background_opacity", 0.8)"#)
    #expect(style.backgroundOpacity == 0.8)
    #expect(style.closeKey == "w")
  }

  @Test @MainActor func onlyTheBackgroundUsesTheConfiguredOpacity() throws {
    let style = try settings("option('background_opacity', 0.8)")
    let layers = TerminalLayers(settings: style)
    let children = try #require(layers.root.sublayers)
    try #require(children.count == 2)
    #expect(children[0].opacity == 0.8)
    #expect(children[0].backgroundColor?.alpha == 1)
    #expect(children[1] === layers.text)
    #expect(!layers.text.isOpaque)
    #expect(layers.text.opacity == 1)
    #expect(layers.root.opacity == 1)
    #expect(!layers.root.isOpaque)
    #expect(TerminalLayers(settings: try settings("")).shaderLayer == nil)
  }

  @Test func cloudsCanBeSelectedTogetherWithOpacity() throws {
    let style = try settings(
      """
      option("background_opacity", 0.8)
      option("background_shader", "hot-pink-clouds")
      """)
    #expect(style.backgroundShader == .hotPinkClouds)
    #expect(style.backgroundOpacity == 0.8)
    #expect(style.closeKey == "w")
  }

  @Test @MainActor func shaderStrengthLeavesWindowAndTextOpacityAlone() throws {
    let style = try settings(
      """
      option("background_opacity", 0.8)
      option("background_shader", "hot-pink-clouds")
      option("background_shader_opacity", 0.6)
      """)
    let layers = TerminalLayers(settings: style)
    #expect(style.backgroundShader == .hotPinkClouds)
    #expect(style.backgroundShaderOpacity == 0.6)
    #expect(layers.shaderLayer?.opacity == 0.8)
    #expect(layers.text.opacity == 1)
    #expect(try settings("").backgroundShaderOpacity == 1)
  }

  @Test(arguments: [
    "turquoise-clouds", "violet-clouds", "blue-clouds", "green-clouds", "amber-clouds",
    "red-clouds",
  ])
  @MainActor func cloudPalettesShareTheSameLayerAndOpacityRules(_ name: String) throws {
    let style = try settings("option('background_shader', '\(name)')")
    #expect(style.backgroundShader.rawValue == name)
    #expect(TerminalLayers(settings: style).shaderLayer?.opacity == 1)
    #expect(style.closeKey == "w")
  }

  @Test @MainActor func onlyAVisibleShaderGetsASeparateMetalSurface() throws {
    let shader = "option('background_shader', 'hot-pink-clouds')\n"
    let style = try settings(shader + "option('background_opacity', 0.8)")
    let layers = TerminalLayers(settings: style)
    let clouds = try #require(layers.shaderLayer)
    #expect(layers.root.sublayers?.first === clouds)
    #expect(clouds.opacity == 0.8)
    #expect(layers.text.opacity == 1)
    #expect(clouds.device?.registryID == layers.text.device?.registryID)
    #expect(clouds.pixelFormat == .bgra8Unorm)
    let clear = try settings(shader + "option('background_opacity', 0)")
    #expect(TerminalLayers(settings: clear).shaderLayer == nil)
    #expect(TerminalLayers().shaderLayer == nil)
  }

  @Test @MainActor func zeroStrengthSkipsTheMetalBackground() throws {
    let style = try settings(
      """
      option("background_opacity", 0.8)
      option("background_shader", "hot-pink-clouds")
      option("background_shader_opacity", 0)
      """)
    let layers = TerminalLayers(settings: style)
    #expect(layers.shaderLayer == nil)
    #expect(layers.root.sublayers?.first?.opacity == 0.8)
    #expect(style.closeKey == "w")
  }

  @Test @MainActor func resizingCapsOnlyTheShaderAndMaintainsItsAspectRatio() throws {
    let style = try settings("option('background_shader', 'hot-pink-clouds')")
    let layers = TerminalLayers(settings: style)
    let clouds = try #require(layers.shaderLayer)
    for (width, height) in [(900, 560), (2560, 1440), (660, 2200)] {
      let bounds = CGRect(x: 0, y: 0, width: width, height: height)
      let pixels = CGSize(width: width * 2, height: height * 2)
      layers.resize(in: bounds, pixels: pixels, scale: 2)
      #expect(layers.text.frame == bounds)
      #expect(layers.text.drawableSize == pixels)
      #expect(layers.text.contentsScale == 2)
      #expect(clouds.frame == bounds)
      let size = clouds.drawableSize
      #expect(max(size.width, size.height) == min(1280, max(bounds.width, bounds.height)))
      #expect(abs(size.width - size.height * bounds.width / bounds.height) < 1)
    }
  }

  @Test(arguments: ["-0.1", "1.01", "0/0", "1/0", "'eighty'"])
  func invalidOpacityRejectsTheConfiguration(_ value: String) throws {
    let style = try settings("option('background_opacity', \(value))")
    #expect(style.backgroundOpacity == 1)
    #expect(style.closeKey.isEmpty)
  }

  @Test(arguments: [
    "option('background_shader', '/tmp/other.metal')",
    "option('background_shader', '/tmp/other.metal')\noption('background_shader', 'none')",
    "option('background_shader_opacity', -0.01)",
    "option('background_shader_opacity', 1.01)",
    "option('background_shader_opacity', 0/0)",
  ])
  func unknownOrInvalidOptionsRejectTheConfiguration(_ options: String) throws {
    let style = try settings(options)
    #expect(style.backgroundOpacity == 1)
    #expect(style.backgroundShader == .none)
    #expect(style.closeKey.isEmpty)
  }

  /// The other apps and HyprKeepr follow the same rule.
  @Test func theLastValueOfAnOptionWins() throws {
    let style = try settings(
      """
      option("background_opacity", 0.5)
      option("background_opacity", 0.6)
      option("link_target", "new_window")
      option("link_target", "new_tab")
      option("language", "fr")
      """)
    #expect(style.backgroundOpacity == 0.6)
    #expect(style.linkTarget == .newTab)
    #expect(style.closeKey == "w")
  }

  @Test @MainActor func aPlainBackgroundDoesNotNeedAnExtraMetalLayer() throws {
    for options in [
      "", "option('background_shader', 'none')", "option('background_opacity', 1)",
      "option('background_opacity', 0)",
    ] {
      let layers = TerminalLayers(settings: try settings(options))
      #expect(layers.shaderLayer == nil)
      #expect(layers.root.sublayers?.compactMap { $0 as? CAMetalLayer } == [layers.text])
    }
    #expect(TerminalLayers().root is CAMetalLayer)
  }
}
