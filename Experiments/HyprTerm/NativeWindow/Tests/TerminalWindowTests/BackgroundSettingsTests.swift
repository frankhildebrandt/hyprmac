import Foundation
import TerminalWindow
import Testing

@Suite(
  .enabled(if: FileManager.default.isExecutableFile(atPath: "/opt/homebrew/opt/luajit/bin/luajit")))
struct BackgroundSettingsTests {
  private func settings(_ options: String) throws -> WindowSettings {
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

  @Test(arguments: ["-0.1", "1.01", "0/0", "1/0", "'eighty'"])
  func invalidOpacityRejectsTheConfiguration(_ value: String) throws {
    let style = try settings("option('background_opacity', \(value))")
    #expect(style.backgroundOpacity == 1)
    #expect(style.closeKey.isEmpty)
  }

  @Test(arguments: [
    "option('background_opacity', 0.5)\noption('background_opacity', 0.6)",
    "option('background_shader', 'none')\noption('background_shader', 'hot-pink-clouds')",
    "option('background_shader', '/tmp/other.metal')",
  ])
  func repeatedOrUnknownOptionsRejectTheConfiguration(_ options: String) throws {
    let style = try settings(options)
    #expect(style.backgroundOpacity == 1)
    #expect(style.backgroundShader == .none)
    #expect(style.closeKey.isEmpty)
  }

  @Test func aPlainOpaqueWindowDoesNotNeedALayerBehindTheText() throws {
    #expect(try !settings("").needsBackgroundLayer)
    #expect(try !settings("option('background_shader', 'none')").needsBackgroundLayer)
    #expect(try !settings("option('background_opacity', 1)").needsBackgroundLayer)
    #expect(try settings("option('background_opacity', 0)").needsBackgroundLayer)
    #expect(try settings("option('background_shader', 'hot-pink-clouds')").needsBackgroundLayer)
  }
}
