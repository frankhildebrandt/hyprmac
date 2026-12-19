import Metal
import TerminalWindow
import Testing

struct CloudTests {
  @Test(arguments: [0, 64, 128, 192]) func theTopOfANarrowTileRemainsDark(_ time: Int) throws {
    let target = try testTexture(width: 340, height: 1100)
    let clouds = try HotPinkClouds(device: target.device)
    let pixels = try render(clouds, into: target, at: Float(time))
    let brightest = pixels.prefix(110 * target.width).map { ($0 >> 16) & 255 }.max()
    #expect(try #require(brightest) < 90)
  }

  @Test func theCloudsDriftWhileTheTerminalIsIdle() throws {
    let target = try testTexture(width: 360, height: 224)
    let clouds = try HotPinkClouds(device: target.device)
    let start = try render(clouds, into: target, at: 0)
    let later = try render(clouds, into: target, at: 12)
    let changed = zip(start, later).count { $0 != $1 }
    #expect(changed > start.count / 4)
  }

  @Test func theCloudsHaveHotPinkHighlightsAndDarkSkyBehindThePrompt() throws {
    let target = try testTexture(width: 480, height: 300)
    let clouds = try HotPinkClouds(device: target.device)
    let pixels = try render(clouds, into: target, at: 0)
    let pink = pixels.count { pixel in
      let red = (pixel >> 16) & 255
      let green = (pixel >> 8) & 255
      let blue = pixel & 255
      return red >= 150 && green < 70 && blue > 80 && blue < red
    }
    #expect(pink > pixels.count / 50)
    #expect(pixels.prefix(30 * target.width).allSatisfy { ($0 >> 16) & 255 < 90 })
    #expect(pixels.allSatisfy { $0 >> 24 == 255 })
  }

  private func render(_ clouds: HotPinkClouds, into target: MTLTexture, at time: Float) throws
    -> [UInt32]
  {
    let command = try clouds.encode(into: target, at: time)
    command.commit()
    command.waitUntilCompleted()
    try #require(command.status == .completed)
    return readPixels(target)
  }
}
