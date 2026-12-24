import Foundation
import TerminalWindow
import Testing

extension BackgroundSettingsTests {
  @Test func randomPicksOnceForEachProjectAndKeepsTheChoiceOnReturn() async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let app = root.appending(path: "App")
    let web = root.appending(path: "Web")
    let code = root.appending(path: "Code")
    let worktree = root.appending(path: "Worktree")
    for folder in [app, web, code, worktree] {
      try FileManager.default.createDirectory(
        at: folder.appending(path: "src"), withIntermediateDirectories: true)
    }
    defer { try? FileManager.default.removeItem(at: root) }
    try "option('background_shader','random')".write(
      to: app.appending(path: ".hyprterm.lua"), atomically: true, encoding: .utf8)
    try FileManager.default.createDirectory(
      at: code.appending(path: ".git"), withIntermediateDirectories: false)
    try "gitdir: placeholder".write(
      to: worktree.appending(path: ".git"), atomically: true, encoding: .utf8)
    let config = try settings(
      """
      option("background_shader", "random")
      option("background_shader_opacity", 0.6)
      project("\(web.path)", { background_shader = "random" })
      """)
    let window = BackgroundResolver(settings: config)
    var selected: [URL: ShaderStyle] = [:]
    for folder in [app, web, code, worktree, root] {
      let style = await window.background(in: folder, appearance: config.appearance).shaderStyle
      #expect(!["none", "random"].contains(style.shader.rawValue))
      #expect(style.opacity == 0.6)
      selected[folder] = style
    }
    #expect(Set(selected.values.map(\.shader)).count == selected.count)
    for folder in [worktree, app, code, web] {
      let same = await window.background(
        in: folder.appending(path: "src"), appearance: config.appearance)
      #expect(same.shaderStyle == selected[folder])
    }
    #expect(
      await window.background(in: nil, appearance: config.appearance).shaderStyle
        == selected[root])
  }
}
