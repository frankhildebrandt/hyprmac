import Foundation
import TerminalWindow
import Testing

extension SessionTests {
  @Test(.timeLimit(.minutes(1))) @MainActor
  func aSilentChangeOfDirectorySwitchesTheLiveBackgroundAndRestoresIt() async throws {
    let home = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let app = home.appending(path: "App")
    try FileManager.default.createDirectory(
      at: app.appending(path: "src"), withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: home) }
    try """
    option("background_opacity", 0.8)
    option("background_shader", "hot-pink-clouds")
    option("background_shader_opacity", 0.6)
    """.write(to: home.appending(path: ".hyprterm.lua"), atomically: true, encoding: .utf8)
    try """
    option("background_opacity", 0.42)
    option("background_shader", "turquoise-clouds")
    """.write(to: app.appending(path: ".hyprterm.lua"), atomically: true, encoding: .utf8)
    try """
    stty -echo
    cd App/src || exit 31
    read -r -t 4 || exit 32
    cd || exit 33
    read -r -t 4 || exit 34
    exit 0
    """.write(to: home.appending(path: ".zshrc"), atomically: true, encoding: .utf8)
    let (styles, updates) = AsyncStream<BackgroundStyle>.makeStream()
    let (events, report) = AsyncStream<WindowSession.Event>.makeStream()
    let session = WindowSession(
      program: .shell(home: home, loginShell: "/bin/zsh"),
      display: { _ in },
      event: { event in
        report.yield(event)
        updates.finish()
      })
    let settings = WindowSettings(config: home.appending(path: "missing.lua"))
    let monitor = BackgroundMonitor(settings: settings, session: session) { updates.yield($0) }
    defer {
      monitor.setVisible(false)
      session.close()
    }
    session.resize(width: 640, height: 360, scale: 1)
    monitor.setVisible(true)
    var changes = styles.makeAsyncIterator()
    var current = try #require(await changes.next())
    while current.shaderStyle.shader != .turquoiseClouds {
      current = try #require(await changes.next())
    }
    #expect(current.opacity == 0.42)
    session.send(TerminalInput("\r"))
    let restored = try #require(await changes.next())
    #expect(restored.opacity == 0.8)
    #expect(restored.shaderStyle == ShaderStyle(shader: .hotPinkClouds, opacity: 0.6))
    session.send(TerminalInput("\r"))
    var results = events.makeAsyncIterator()
    #expect(await results.next() == .stopped)
    #expect(await session.waitStatus == 0)
  }
}

extension SessionTests {
  @Test(.timeLimit(.minutes(1))) @MainActor
  func updatingTheBackdropPreservesTheRandomChoiceAcrossVisibilityChanges() async throws {
    let source = WindowSettings(config: URL(filePath: "/dev/null"))
    var look = source.appearance
    try look.set(.shader, to: "random")
    let session = WindowSession(program: .fixture(fixture), display: { _ in }, event: { _ in })
    let (styles, updates) = AsyncStream<BackgroundStyle>.makeStream()
    let monitor = BackgroundMonitor(settings: source.applying(look), session: session) {
      updates.yield($0)
    }
    defer {
      monitor.setVisible(false)
      session.close()
    }
    var changes = styles.makeAsyncIterator()
    monitor.setVisible(true)
    let first = try #require(await changes.next())
    try #require(first.shaderStyle.shader.isEffect)
    monitor.setVisible(false)
    try look.set(.shaderOpacity, to: "0.37")
    monitor.update(look)
    monitor.setVisible(true)
    let next = try #require(await changes.next())
    try #require(next.shaderStyle.opacity == 0.37)
    #expect(next.shaderStyle.shader == first.shaderStyle.shader)
    try look.set(.shader, to: "water")
    monitor.update(look)
    #expect(await changes.next()?.shaderStyle.shader == .water)
    try look.set(.shader, to: "random")
    monitor.update(look)
    #expect(await changes.next()?.shaderStyle.shader == first.shaderStyle.shader)
  }
}
