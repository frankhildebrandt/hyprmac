import Foundation
import TerminalWindow
import Testing

extension BackgroundSettingsTests {
  @Test func aProjectCanOverrideIndividualControlsWithoutActivatingOtherMotifs() throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: root) }
    let file = root.appending(path: ".hyprterm.lua")
    let config = try settings(
      """
      option("background_shader", "hot-pink-clouds")
      shader("violet-clouds", { speed = 0.4, scale = 1.4 })
      """)
    try """
    option('background_shader', 'violet-clouds')
    shader("hot-pink-clouds", { scale = 2 })
    shader("violet-clouds", {
      speed = 0.2, -- gentle drift
      glow = 1.35,
    })
    """.write(to: file, atomically: true, encoding: .utf8)
    let active = config.background(in: root).shaderStyle
    #expect(active.shader == .violetClouds)
    #expect(active.settings == ["speed": 0.2, "scale": 1.4, "glow": 1.35, "coverage": 0.5])
    #expect(config.background(in: nil).shaderStyle.settings["scale"] == 1)
  }

  @Test(arguments: [
    "shader('violet-clouds', {})", "shader('none', {speed=0.1})",
    "shader('blue-clouds', {scale=0})", "shader('green-clouds', {speed=5})",
    "shader('red-clouds', {glow=1/0})", "shader('hot-pink-clouds', {unknown=1})",
    "shader('red-clouds', {speed=1})\nshader('red-clouds', {scale=2})",
  ])
  func unknownAndOutOfRangeShaderOptionsAreRejected(_ line: String) throws {
    #expect(try settings(line).closeKey.isEmpty)
  }

  @Test func eachSelectedShaderUsesItsOwnLuaSettings() throws {
    let config = try settings(
      """
      shader("violet-clouds", { speed = 0, glow = 0.8 })
      option("background_shader", "hot-pink-clouds")
      project("/Code", { background_shader = "violet-clouds" })
      shader("hot-pink-clouds", { speed = 0.4, scale = 1.6, coverage = 0.7 })
      """)
    let global = config.background(in: nil).shaderStyle
    #expect(global.settings == ["speed": 0.4, "scale": 1.6, "coverage": 0.7, "glow": 1])
    #expect(config.shaderStyle == global)
    let project = config.background(in: URL(filePath: "/Code")).shaderStyle
    #expect(project.settings == ["speed": 0, "scale": 1, "coverage": 0.5, "glow": 0.8])
    #expect(config.shaderStyle(in: URL(filePath: "/Code")) == project)
    #expect(config.closeKey == "w")
  }
}
