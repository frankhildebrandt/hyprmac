import Foundation
import Metal
import TerminalWindow
import Testing
import VTSession

extension SessionTests {
  @Test(arguments: [1.0, 2.0])
  func ghosttyPixelsAreCopiedAtNativeSizeAndThePaddingMatches(_ scale: Double) throws {
    let surface = try TerminalSurface(scale: scale)
    let grid = try #require(surface.grid(width: 642, height: 324))
    let terminal = try Terminal()
    try terminal.resize(columns: grid.columns, rows: grid.rows)
    try terminal.setColors(foreground: 0xE2_E6EF, background: 0x16_181D)
    terminal.write(Data("\u{1B}[48;2;24;80;128m \u{1B}[0m".utf8))
    let texture = try testTexture(width: 642, height: 324)
    try surface.draw(terminal, grid: grid, into: texture)
    let pixels = readPixels(texture)
    #expect(pixels.first == 0xFF16_181D)
    #expect(pixels.last == 0xFF16_181D)
    #expect(pixels[grid.top * 642 + grid.left - 1] == 0xFF16_181D)
    #expect(pixels[grid.top * 642 + grid.left] == 0xFF18_5080)
    #expect(pixels.filter { $0 == 0xFF18_5080 }.count == grid.cellWidth * grid.cellHeight)
  }
}

func testTexture(width: Int, height: Int) throws -> MTLTexture {
  let device = try #require(MTLCreateSystemDefaultDevice())
  let descriptor = MTLTextureDescriptor.texture2DDescriptor(
    pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
  descriptor.storageMode = .shared
  descriptor.usage = .renderTarget
  return try #require(device.makeTexture(descriptor: descriptor))
}

func readPixels(_ texture: MTLTexture) -> [UInt32] {
  var pixels = [UInt32](repeating: 0, count: texture.width * texture.height)
  texture.getBytes(
    &pixels, bytesPerRow: texture.width * 4,
    from: MTLRegionMake2D(0, 0, texture.width, texture.height), mipmapLevel: 0)
  return pixels
}

func readPixels(_ frame: WindowFrame) throws -> [UInt32] {
  let texture = try testTexture(width: frame.grid.width, height: frame.grid.height)
  try frame.draw(into: texture)
  return readPixels(texture)
}

func renderPixels(
  _ pipeline: BackgroundPipeline, into target: MTLTexture, at time: Float, style: ShaderStyle
) throws -> [UInt32] {
  let command = try pipeline.encode(into: target, at: time, style: style)
  command.commit()
  command.waitUntilCompleted()
  try #require(command.status == .completed)
  return readPixels(target)
}

extension SessionTests {
  @Test func aDrawableFromAPreviousWindowSizeIsNeverStretched() throws {
    let surface = try TerminalSurface(scale: 1)
    let grid = try #require(surface.grid(width: 640, height: 324))
    let terminal = try Terminal()
    try terminal.resize(columns: grid.columns, rows: grid.rows)
    let stale = try testTexture(width: 641, height: 324)
    #expect(throws: TerminalSurface.SurfaceError.staleSize) {
      try surface.draw(terminal, grid: grid, into: stale)
    }
  }

  @Test func snapshotReachesTheCopiedImageBeforeTheFixtureContinues() throws {
    let probe = try SmokeProbe(fixture: fixture, width: 640, height: 360, scale: 1)
    let target = try testTexture(width: 640, height: 360)
    let frame = try probe.draw(into: target)
    try probe.verify(frame)
    #expect(readPixels(target).first == 0xFF16_181D)
    #expect(readPixels(target).contains { $0 != 0xFF16_181D })
  }

  @Test func aRedrawOfTheSnapshotIsNotEvidenceForTheEcho() throws {
    let probe = try SmokeProbe(fixture: fixture, width: 1280, height: 720, scale: 2)
    let target = try testTexture(width: 1280, height: 720)
    let stale = try probe.draw(into: target)
    try probe.echo()
    #expect(throws: (any Error).self) { try probe.verify(stale) }
    try probe.verify(probe.draw(into: target))
    #expect(readPixels(target).contains(0xFF75_D1B4))
  }

  @Test(arguments: [1, 2])
  func theResizedSnapshotIncludesTheLiveEchoAndNewChildReport(_ scale: Int) throws {
    let probe = try SmokeProbe(
      fixture: fixture, width: 640 * scale, height: 360 * scale, scale: Double(scale))
    let original = probe.grid
    let first = try testTexture(width: original.width, height: original.height)
    try probe.verify(probe.draw(into: first))
    try probe.echo()
    try probe.verify(probe.draw(into: first))
    let next = try testTexture(width: 560 * scale, height: 300 * scale)
    try probe.reattach(width: next.width, height: next.height)
    #expect(probe.grid.rows < original.rows)
    #expect(probe.grid.columns < original.columns)
    try probe.verify(probe.draw(into: next))
    try probe.finish()
  }
}
