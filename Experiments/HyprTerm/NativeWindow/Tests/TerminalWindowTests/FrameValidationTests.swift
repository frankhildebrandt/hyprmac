import Foundation
import Metal
import TerminalWindow
import Testing
import VTSession

extension SessionTests {
  @Test(arguments: [1.0, 2.0])
  func freshClientsAtTheSameSizeReplaceEveryPixel(_ scale: Double) throws {
    let surface = try TerminalSurface(scale: scale)
    let grid = try #require(surface.grid(width: 1280, height: 720))
    let source = try Terminal()
    try source.resize(columns: grid.columns, rows: grid.rows)
    let target = try testTexture(width: grid.width, height: grid.height)
    let independent = try testTexture(width: grid.width, height: grid.height)
    let plain = try TerminalSurface(scale: scale)
    var last: [UInt32]?
    for row in [2, 9, 14, 11] {
      let state = Data("\u{1B}[2J\u{1B}[\(row);3H\u{1B}[48;2;24;80;128mΩ界 #\(row)\u{1B}[0m".utf8)
      source.write(state)
      let view = try Terminal(snapshot: source.snapshot())
      try surface.draw(view, grid: grid, into: target)
      try plain.draw(source, grid: grid, into: independent)
      let actual = readPixels(target)
      try #require(actual.contains(0xFF18_5080))
      let changed = actual != last
      try #require(changed)
      let matches = actual.elementsEqual(readPixels(independent))
      #expect(matches)
      last = actual
    }
  }

  @Test(arguments: [false, true])
  func theProbeRejectsStalePixelsBelowTheTextOrInTheMargin(_ inMargin: Bool) throws {
    let probe = try SmokeProbe(fixture: fixture, width: 640, height: 360, scale: 1)
    let target = try testTexture(width: 640, height: 360)
    try probe.verify(probe.draw(into: target))

    var pixel: UInt32 = 0xFFFF_0000
    let x = inMargin ? 0 : target.width / 2
    target.replace(
      region: MTLRegionMake2D(x, target.height / 2, 1, 1), mipmapLevel: 0,
      withBytes: &pixel, bytesPerRow: 4)
    let queue = try #require(target.device.makeCommandQueue())
    let command = try #require(queue.makeCommandBuffer())
    let badFrame = try SmokeFrame(grid: probe.grid, target: target, command: command)
    command.commit()
    command.waitUntilCompleted()
    try #require(command.status == .completed)
    #expect(throws: (any Error).self) { try probe.verify(badFrame) }
  }
}
