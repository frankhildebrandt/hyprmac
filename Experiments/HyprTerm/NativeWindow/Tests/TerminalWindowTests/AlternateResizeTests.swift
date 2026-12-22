import Foundation
import TerminalWindow
import Testing

extension SessionTests {
  @Test(.timeLimit(.minutes(1)), arguments: [true, false])
  func aFullScreenResizeUsesTheProgramResponseOrKeepsTheLastContent(responds: Bool) async throws {
    let (frames, report) = AsyncStream<(grid: Grid, mark: Bool, secondRow: Bool)>.makeStream()
    let window = WindowSession(
      program: .fixture(fixture),
      display: { frame in
        let grid = frame.grid
        let image = try testTexture(width: grid.width, height: grid.height)
        try frame.draw(into: image)
        let pixels = readPixels(image)
        let start = (grid.top + grid.cellHeight) * grid.width
        let row = pixels[start..<(start + grid.cellHeight * grid.width)]
        report.yield((grid, pixels.contains(0xFF75_D1B4), row.contains { $0 != 0xFF16_181D }))
      }, event: { _ in report.finish() })
    defer { window.close() }
    var images = frames.makeAsyncIterator()
    window.resize(width: 640, height: 360, scale: 1)
    try #require(await images.next() != nil)
    // The fixture answers SIGWINCH on row two. Raw cat ignores it and leaves only the mark.
    if !responds { window.send(TerminalInput("y", control: true)) }
    window.send(TerminalInput("\u{1B}[?1049h\u{1B}[H\u{1B}[2J\u{1B}[48;2;117;209;180m   \r"))
    let prior = try #require(await images.next())
    try #require(prior.mark && !prior.secondRow)
    // One pixel of padding needs no answer from the program, even during a continuous drag.
    let grid = prior.grid
    let margin = grid.width == Int(grid.columns) * grid.cellWidth + 24 ? 641 : 639
    window.resize(width: margin, height: 360, scale: 1)
    // A repeated size notification must not flush the old layout while waiting for the program.
    for _ in 0..<2 { window.resize(width: 800, height: 360, scale: 1) }
    let padded = try #require(await images.next())
    try #require(padded.grid.width == margin)
    #expect(padded.grid.columns == grid.columns)
    let first = try #require(await images.next())
    #expect(first.grid.width == 800)
    #expect(first.mark)
    #expect(first.secondRow == responds)
  }
}
