import Foundation
import TerminalWindow
import Testing
import VTSession

extension SessionTests {
  @Test func newColorsRepaintExistingTextAndCursorButPreserveExplicitCellColors() throws {
    let surface = try TerminalSurface(scale: 1, transparentBackground: true)
    let grid = try #require(surface.grid(width: 640, height: 340))
    let terminal = try Terminal()
    try terminal.resize(columns: grid.columns, rows: grid.rows)
    let target = try testTexture(width: grid.width, height: grid.height)
    terminal.write(Data("█\u{1B}[38;2;117;209;180m█\u{1B}[0m".utf8))
    func draw() throws -> [UInt32] {
      try surface.draw(terminal, grid: grid, into: target)
      return readPixels(target)
    }
    let before = try draw()
    try terminal.setColors(foreground: 0xEE5522, background: 0x050607, cursor: 0x44AAFF)
    let after = try draw()
    #expect(!before.contains(0xffEE_5522))
    #expect(after.contains(0xffEE_5522))
    #expect(after.contains(0xff75_D1B4))
    #expect(after.contains(0xff44_AAFF))
    #expect(after.last == 0)
    try terminal.setColors(foreground: 0xEE5522, background: 0x050607)
    #expect(try !draw().contains(0xff44_AAFF))
  }
}

extension BackgroundSettingsTests {
  @Test @MainActor func theBaseColorChangesInPlaceAndTintsEveryShader() throws {
    let first = try settings("option('background_color', '#441122')")
    let second = try settings("option('background_color', '#E03070')")
    let layers = TerminalLayers(settings: first)
    let plane = try #require(layers.root.sublayers?.first)
    layers.apply(second.background(in: nil))
    #expect(layers.root.sublayers?.first === plane)
    let components = try #require(plane.backgroundColor?.components)
    #expect(components.map { Int(($0 * 255).rounded()) } == [224, 48, 112, 255])
    let texture = try testTexture(width: 128, height: 72)
    let pipeline = try BackgroundPipeline(device: texture.device)
    func sample(_ strength: Double) throws -> [UInt32] {
      let style = try settings(
        """
        option('background_shader', 'starfield')
        option('background_color', '#E03070')
        option('background_shader_opacity', \(strength))
        """)
      let command = try pipeline.encode(into: texture, at: 1, style: style.shaderStyle)
      command.commit()
      command.waitUntilCompleted()
      return readPixels(texture)
    }
    let solid = try sample(0)
    #expect(solid.allSatisfy { $0 == 0xffE0_3070 })
    let half = try sample(0.5)
    let full = try sample(1)
    #expect(
      zip(half, full).allSatisfy { h, f in
        abs(Int((h >> 16) & 255) * 2 - 224 - Int((f >> 16) & 255)) <= 2
      })
  }
}

extension SessionTests {
  @Test func changingTheFontResizesTheRunningPTYAndKeepsItsEchoAndColors() throws {
    let ready = DispatchSemaphore(value: 0)
    let echoed = DispatchSemaphore(value: 0)
    let changed = DispatchSemaphore(value: 0)
    let ended = DispatchSemaphore(value: 0)
    let window = WindowSession(
      program: .fixture(fixture), transparentBackground: true,
      display: { frame in
        let image = try testTexture(width: frame.grid.width, height: frame.grid.height)
        try frame.draw(into: image)
        let pixels = readPixels(image)
        if pixels.contains(0xff75_D1B4) {
          if frame.grid.cellHeight > 24, frame.grid.columns < 61,
            pixels.contains(0xff44_AAFF), pixels.contains(0xffCC_FF00)
          {
            changed.signal()
          } else {
            echoed.signal()
          }
        }
        ready.signal()
      },
      event: { if $0 == .stopped { ended.signal() } })
    defer { window.close() }
    window.resize(width: 640, height: 360, scale: 1)
    try #require(ready.wait(timeout: .now() + 5) == .success)
    window.send(TerminalInput("█\r"))
    try #require(echoed.wait(timeout: .now() + 3) == .success)
    var appearance = TerminalAppearance()
    try appearance.set(.family, to: "Menlo")
    try appearance.set(.size, to: "24")
    try appearance.set(.cursor, to: "#44AAFF")
    try appearance.set(.foreground, to: "#CCFF00")
    window.apply(appearance)
    try #require(changed.wait(timeout: .now() + 3) == .success)
    window.send(TerminalInput("d", control: true))
    #expect(ended.wait(timeout: .now() + 3) == .success)
  }
}

extension SessionTests {
  @Test(.timeLimit(.minutes(1)))
  func aNewWindowUsesItsFontAndColorsInTheFirstSnapshot() async throws {
    var look = TerminalAppearance()
    try look.set(.size, to: "25")
    try look.set(.cursor, to: "#44AAFF")
    try look.set(.foreground, to: "#FFDD22")
    try look.set(.background, to: "#280624")
    let (snapshots, output) = AsyncStream<(Grid, [UInt32])>.makeStream()
    let window = WindowSession(
      program: .fixture(fixture), appearance: look,
      display: { frame in
        let image = try testTexture(width: frame.grid.width, height: frame.grid.height)
        try frame.draw(into: image)
        output.yield((frame.grid, readPixels(image)))
      }, event: { _ in output.finish() })
    defer { window.close() }
    var stream = snapshots.makeAsyncIterator()
    window.resize(width: 640, height: 360, scale: 1)
    let (grid, pixels) = try #require(await stream.next())
    #expect(grid.cellHeight > 24)
    #expect(pixels.first == 0xff28_0624)
    #expect(pixels[grid.top * grid.width + grid.left + 500] == 0xff28_0624)
    #expect(pixels.contains(0xff44_AAFF))
    #expect(pixels.contains(0xffFF_DD22))
  }
}
