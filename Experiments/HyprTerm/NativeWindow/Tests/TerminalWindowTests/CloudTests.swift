import Metal
import TerminalWindow
import Testing

struct CloudTests {
  @Test(arguments: [0, 64, 128, 192]) func theTopOfANarrowTileRemainsDark(_ time: Int) throws {
    let target = try testTexture(width: 340, height: 1100)
    let clouds = try BackgroundPipeline(device: target.device)
    let pixels = try render(clouds, into: target, at: Float(time))
    let brightest = pixels.prefix(110 * target.width).map { ($0 >> 16) & 255 }.max()
    #expect(try #require(brightest) < 90)
  }

  @Test func theCloudsDriftWhileTheTerminalIsIdle() throws {
    let target = try testTexture(width: 360, height: 224)
    let clouds = try BackgroundPipeline(device: target.device)
    let start = try render(clouds, into: target, at: 0)
    let later = try render(clouds, into: target, at: 12)
    let changed = zip(start, later).count { $0 != $1 }
    #expect(changed > start.count / 4)
  }

  @Test func theCloudsHaveHotPinkHighlightsAndDarkSkyBehindThePrompt() throws {
    let target = try testTexture(width: 480, height: 300)
    let clouds = try BackgroundPipeline(device: target.device)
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

  @Test func shaderOpacityMixesCloudsWithTheDarkBaseBeforeCompositingTheWindow() throws {
    let target = try testTexture(width: 180, height: 110)
    let clouds = try BackgroundPipeline(device: target.device)
    let full = try render(clouds, into: target, at: 5)
    let mixed = try render(clouds, into: target, at: 5, opacity: 0.6)
    let plain = try render(clouds, into: target, at: 5, opacity: 0)
    #expect(plain.allSatisfy { $0 == 0xFF16_181D })
    #expect(mixed.allSatisfy { $0 >> 24 == 255 })
    for (shift, base) in [(16, 22), (8, 24), (0, 29)] {
      let matches = zip(mixed, full).allSatisfy { actual, original in
        let channel = Int((original >> shift) & 255)
        let expected = (channel * 3 + base * 2 + 2) / 5
        return abs(Int((actual >> shift) & 255) - expected) <= 1
      }
      #expect(matches)
    }
  }

  @Test func switchingPalettesChangesTheHighlightsOnTheSameMetalSurface() throws {
    let target = try testTexture(width: 320, height: 200)
    let clouds = try BackgroundPipeline(device: target.device)
    func check(_ shader: WindowSettings.BackgroundShader, _ hue: (Int, Int, Int) -> Bool) throws {
      let pixels = try render(clouds, into: target, at: 0, shader: shader)
      let highlights = pixels.count { pixel in
        let r = Int(pixel >> 16) & 255
        let g = Int(pixel >> 8) & 255
        let b = Int(pixel) & 255
        return max(r, g, b) > 140 && hue(r, g, b)
      }
      #expect(highlights > pixels.count / 100, "Missing highlights for \(shader.rawValue)")
    }
    try check(.turquoiseClouds) { r, g, b in g > r * 2 && b > r * 2 && abs(g - b) < 40 }
    try check(.violetClouds) { r, g, b in b > r && r > g + 30 }
    try check(.blueClouds) { r, g, b in b > g + 50 && g > r }
    try check(.greenClouds) { r, g, b in g > r + 50 && g > b + 50 }
    try check(.amberClouds) { r, g, b in r > g && g > b + 60 }
    try check(.redClouds) { r, g, b in r > 2 * g && r > 2 * b }
    try check(.hotPinkClouds) { r, g, b in r > b && b > g + 60 }
  }

  @Test func disablingTheShaderClearsThePreviousProjectOnTheSameSurface() throws {
    let target = try testTexture(width: 128, height: 72)
    let clouds = try BackgroundPipeline(device: target.device)
    _ = try render(clouds, into: target, at: 1, shader: .turquoiseClouds)
    let solid = try render(clouds, into: target, at: 2, shader: .none)
    #expect(solid.allSatisfy { $0 == 0xFF16_181D })
  }

  @Test func eachControlChangesTheRenderedCloudsAndZeroSpeedFreezesTime() throws {
    let target = try testTexture(width: 192, height: 128)
    let clouds = try BackgroundPipeline(device: target.device)
    let still = try render(clouds, into: target, at: 0)
    let frozen = try render(clouds, into: target, at: 23, settings: ["speed": 0])
    #expect(still.elementsEqual(frozen))
    for (name, value) in [("scale", 1.7), ("coverage", 0.9), ("glow", 0.1)] {
      let changed = try render(clouds, into: target, at: 0, settings: [name: value])
      let difference = zip(still, changed).count { $0 != $1 }
      #expect(difference > still.count / 20, "\(name) should alter the scene")
    }
  }

  private func render(
    _ clouds: BackgroundPipeline, into target: MTLTexture, at time: Float,
    shader: WindowSettings.BackgroundShader = .hotPinkClouds, opacity: Double = 1,
    settings: [String: Double] = [:]
  ) throws
    -> [UInt32]
  {
    let style = ShaderStyle(shader: shader, opacity: opacity, settings: settings)
    let command = try clouds.encode(into: target, at: time, style: style)
    command.commit()
    command.waitUntilCompleted()
    try #require(command.status == .completed)
    return readPixels(target)
  }
}
