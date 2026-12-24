import Foundation
import TerminalWindow
import Testing

extension BackgroundSettingsTests {
  @Test @MainActor func aProjectOnlyConsumesAMetalSurfaceWhenItsShaderIsVisible() throws {
    let rule = "project('/A', {background_shader='amber-clouds'})"
    let projectOnly = try settings(rule)
    #expect(projectOnly.appearance.shader == .none)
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
    #expect(config.appearance.opacity == 1)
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
    let app = config.background(in: root).shaderStyle
    let docs = config.background(in: root.appending(path: "docs/chapter")).shaderStyle
    let examples = config.background(in: root.appending(path: "docs/examples/demo")).shaderStyle
    #expect(app == ShaderStyle(shader: .violetClouds, opacity: 0.7))
    #expect(docs == ShaderStyle(shader: .violetClouds, opacity: 0.3))
    #expect(examples == ShaderStyle(shader: .none, opacity: 0.3))
    #expect(config.background(in: root.deletingLastPathComponent()) == config.background(in: nil))
  }

  @Test func aProjectAppliesToItsDirectoryAndDescendantsButNotToSimilarNames() throws {
    let config = try settings(
      """
      option("background_shader", "hot-pink-clouds")
      option("background_shader_opacity", 0.6)
      project("/Code/HyprMac", { background_shader = "turquoise-clouds" })
      """)
    let code = URL(filePath: "/Code")
    let project = code.appending(path: "HyprMac")
    let turquoise = ShaderStyle(shader: .turquoiseClouds, opacity: 0.6)
    let pink = ShaderStyle(shader: .hotPinkClouds, opacity: 0.6)
    #expect(config.background(in: project).shaderStyle == turquoise)
    #expect(config.background(in: project.appending(path: "Sources/A B")).shaderStyle == turquoise)
    #expect(config.background(in: code.appending(path: "HyprMac-old")).shaderStyle == pink)
    #expect(config.background(in: code).shaderStyle == pink)
    #expect(config.background(in: nil).shaderStyle == pink)
    #expect(config.closeKey == "w")
  }

  /// A folder below the real home could hold a project file, so check only the rules.
  @Test func aTildeInAProjectRuleMeansTheHomeFolder() throws {
    let rule = "project('~/Code', {background_shader='none'})\n"
    let home = FileManager.default.homeDirectoryForCurrentUser.path
    #expect(try settings(rule).configError == nil)
    #expect(try settings(rule + rule.replacing("~", with: home)).configError != nil)
  }
}
