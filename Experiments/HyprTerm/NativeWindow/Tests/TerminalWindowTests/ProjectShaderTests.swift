import Foundation
import TerminalWindow
import Testing

extension BackgroundSettingsTests {
  @Test @MainActor func aProjectOnlyConsumesAMetalSurfaceWhenItsShaderIsVisible() throws {
    let rule = "project('/A', {background_shader='amber-clouds'})"
    let projectOnly = try settings(rule)
    #expect(projectOnly.shaderStyle.shader == .none)
    let layers = TerminalLayers(settings: projectOnly)
    #expect(layers.shaderLayer == nil)
    layers.apply(projectOnly.background(in: URL(filePath: "/A")))
    #expect(layers.shaderLayer != nil)
    let invisible = try settings("option('background_opacity', 0)\n" + rule)
    layers.apply(invisible.background(in: URL(filePath: "/A")))
    #expect(layers.shaderLayer == nil)
    let identical = try settings("option('background_shader', 'amber-clouds')\n" + rule)
    #expect(identical.background(in: nil) == identical.background(in: URL(filePath: "/A")))
    let disabled = try settings(
      """
      option("background_shader", "hot-pink-clouds")
      project("/Quiet", {background_shader = "none"})
      """)
    #expect(!disabled.background(in: URL(filePath: "/Quiet")).drawsShader)
  }

  @Test(arguments: [
    "project('repo', {background_shader='none'})",
    "project('~someone/private', {background_shader='none'})",
    "project('/A', {})",
    "project('/A', {background_shader='none'}, true)",
    "project('/A', {background_shader=false})",
    "project('/A', {background_shader=''})",
    "project('/A', {background_shader='blue-clouds', unexpected=12})",
    "project('/A', {background_shader='file.metal'})",
    "project('/A', {background_shader_opacity='0.5'})",
    "project('/A', {background_shader_opacity=1.1})",
    "project('/A', {background_shader_opacity=0/0})",
    "project('/A', {background_shader='none'}) project('/A/./', {background_shader='blue-clouds'})",
  ])
  func invalidProjectRulesRejectTheWholeFile(_ rule: String) throws {
    let config = try settings("option('background_opacity', 0.8)\n" + rule)
    #expect(config.backgroundOpacity == 1)
    #expect(config.closeKey.isEmpty)
  }

  @Test func nestedProjectsInheritUnspecifiedValuesRegardlessOfDeclarationOrder() throws {
    let config = try settings(
      """
      project("/Code/My App/docs", { background_shader_opacity = 0.3 })
      project("/Code/My App", { background_shader = "violet-clouds", background_shader_opacity = 0.7 })
      project("/Code/My App/docs/examples", { background_shader = "none" })
      option("background_shader", "hot-pink-clouds")
      option("background_shader_opacity", 0.6)
      """)
    let root = URL(filePath: "/Code/My App")
    let app = config.shaderStyle(in: root)
    let docs = config.shaderStyle(in: root.appending(path: "docs/chapter"))
    let examples = config.shaderStyle(in: root.appending(path: "docs/examples/demo"))
    #expect(app == ShaderStyle(shader: .violetClouds, opacity: 0.7))
    #expect(docs == ShaderStyle(shader: .violetClouds, opacity: 0.3))
    #expect(examples == ShaderStyle(shader: .none, opacity: 0.3))
    #expect(config.shaderStyle(in: root.deletingLastPathComponent()) == config.shaderStyle)
  }

  @Test func aProjectAppliesToItsDirectoryAndDescendantsButNotToSimilarNames() throws {
    let config = try settings(
      """
      option("background_shader", "hot-pink-clouds")
      option("background_shader_opacity", 0.6)
      project("~/Code/HyprMac", { background_shader = "turquoise-clouds" })
      """)
    let code = FileManager.default.homeDirectoryForCurrentUser.appending(path: "Code")
    let project = code.appending(path: "HyprMac")
    let turquoise = ShaderStyle(shader: .turquoiseClouds, opacity: 0.6)
    let pink = ShaderStyle(shader: .hotPinkClouds, opacity: 0.6)
    #expect(config.shaderStyle(in: project) == turquoise)
    #expect(config.shaderStyle(in: project.appending(path: "Sources/A B")) == turquoise)
    #expect(config.shaderStyle(in: code.appending(path: "HyprMac-old")) == pink)
    #expect(config.shaderStyle(in: code) == pink)
    #expect(config.shaderStyle(in: nil) == pink)
    #expect(config.closeKey == "w")
  }
}
