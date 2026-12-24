import Foundation
import HyprIPC
import TerminalWindow
import Testing

extension BackgroundSettingsTests {
  @Test func personalColorsAndFontLoadAlongsideLocalKeys() throws {
    let config = try settings(
      """
      option("font_family", "Menlo")
      option("font_size", 20)
      option("foreground_color", "#c4FF00")
      option("background_color", "#010203")
      option("cursor_color", "#F850A7")
      """)
    #expect(config.closeKey == "w")
    #expect(config.appearance.fontFamily == "Menlo")
    #expect(config.appearance.fontSize == 20)
    #expect(config.appearance.foregroundColor == 0xC4FF00)
    #expect(config.appearance.backgroundColor == 0x010203)
    #expect(config.appearance.cursorColor == 0xF850A7)
  }
}

@Test func onlyInstalledMonospacedFamiliesCanReplaceTheBuiltInFont() throws {
  var look = TerminalAppearance()
  try look.set(.family, to: "Menlo")
  for name in ["Helvetica", "No such family d7fa40b7", "Menlo\0Monaco"] {
    #expect(throws: CommandError.self) { try look.set(.family, to: name) }
    #expect(look.fontFamily == "Menlo")
  }
  try look.set(.family, to: "default")
  #expect(look.fontFamily.isEmpty)
}

extension BackgroundSettingsTests {
  @Test func aViewChangeRecomputesInheritedValuesWithoutReplacingProjectRules() throws {
    let path = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: path, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: path) }
    let base = try settings(
      """
      option("background_opacity", 0.8)
      option("background_shader", "hot-pink-clouds")
      project("\(path.path)", { background_shader = "aurora", background_opacity = 0.7 })
      """)
    var look = base.appearance
    try look.set(.shader, to: "water")
    try look.set(.opacity, to: "0.5")
    try look.set(.shaderOpacity, to: "0.4")
    let live = base.applying(look)
    #expect(live.appearance.shader == .water)
    #expect(live.appearance.opacity == 0.5)
    let project = live.background(in: path)
    #expect(project.opacity == 0.7)
    #expect(project.shaderStyle.shader == .aurora)
    #expect(project.shaderStyle.opacity == 0.4)
    try "option('background_shader','starfield')".write(
      to: path.appending(path: ".hyprterm.lua"), atomically: true, encoding: .utf8)
    let local = live.background(in: path)
    #expect(local.shaderStyle.shader == .starfield)
    #expect(local.opacity == 0.7)
    #expect(local.shaderStyle.opacity == 0.4)
    #expect(live.closeKey == "w")
    #expect(base.appearance.shader == .hotPinkClouds)
  }
}
