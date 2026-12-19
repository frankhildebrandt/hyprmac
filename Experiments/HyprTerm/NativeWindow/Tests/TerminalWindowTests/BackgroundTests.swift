import Foundation
import Metal
import TerminalWindow
import Testing
import VTSession

extension SessionTests {
  @Test(.timeLimit(.minutes(1)))
  func theLiveSessionKeepsItsTransparentBackgroundAcrossScaleChanges() async throws {
    let (frames, output) = AsyncStream<(Int, UInt32)>.makeStream()
    let window = WindowSession(
      program: .fixture(fixture), transparentBackground: true,
      display: { frame in
        let texture = try testTexture(width: frame.grid.width, height: frame.grid.height)
        try frame.draw(into: texture)
        output.yield((frame.grid.width, readPixels(texture)[0]))
      },
      event: { _ in output.finish() })
    defer { window.close() }
    var images = frames.makeAsyncIterator()
    for scale in [1, 2] {
      let width = 541 * scale
      window.resize(width: width, height: 306 * scale, scale: Double(scale))
      var frame = try #require(await images.next())
      while frame.0 != width { frame = try #require(await images.next()) }
      #expect(frame.1 == 0)
    }
  }

  @Test(arguments: [1.0, 2.0])
  func aTransparentSurfaceKeepsTheCursorTextAndExplicitCellColors(_ scale: Double) throws {
    let surface = try TerminalSurface(scale: scale, transparentBackground: true)
    let grid = try #require(surface.grid(width: 643, height: 325))
    let terminal = try Terminal()
    try terminal.resize(columns: grid.columns, rows: grid.rows)
    try terminal.setColors(foreground: 0xE2_E6EF, background: 0x16_181D)
    terminal.write(Data("\u{1B}[48;2;22;24;29m \u{1B}[0mM█".utf8))
    let target = try testTexture(width: grid.width, height: grid.height)
    try surface.draw(terminal, grid: grid, into: target)
    let image = readPixels(target)
    let start = grid.top * grid.width + grid.left
    func cell(_ column: Int) -> [UInt32] {
      (0..<grid.cellHeight).flatMap { row -> [UInt32] in
        let i = start + grid.width * row + column * grid.cellWidth
        return Array(image[i..<(i + grid.cellWidth)])
      }
    }
    #expect(image.first == 0)
    #expect(image.last == 0)
    #expect(cell(4).allSatisfy { $0 == 0 })
    #expect(cell(0).allSatisfy { $0 == 0xFF16_181D })
    let coverage = cell(1).map { $0 >> 24 }
    #expect(coverage.contains { (1..<255).contains($0) })
    #expect(cell(2).contains(0xFFE2_E6EF))
    #expect(cell(3).contains { $0 >> 24 == 255 })
  }
}
