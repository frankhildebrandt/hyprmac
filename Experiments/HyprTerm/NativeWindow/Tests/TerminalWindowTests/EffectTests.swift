import TerminalWindow
import Testing

@Test(arguments: WindowSettings.BackgroundShader.allCases.filter(\.isEffect))
func anEffectMovesLeavesRoomForTextAndObeysItsControls(
  _ shader: WindowSettings.BackgroundShader
) throws {
  let name = shader.rawValue
  let target = try testTexture(width: 240, height: 150)
  let pipeline = try BackgroundPipeline(device: target.device)
  func render(at time: Float, settings: [String: Double] = [:]) throws -> [UInt32] {
    let style = ShaderStyle(shader: shader, opacity: 1, settings: settings)
    return try renderPixels(pipeline, into: target, at: time, style: style)
  }
  let image = try render(at: 0)
  #expect(image.allSatisfy { $0 >> 24 == 255 })
  let brightness = image.map { pixel in
    (Int(pixel >> 16 & 255) * 21 + Int(pixel >> 8 & 255) * 72 + Int(pixel & 255) * 7) / 100
  }
  let range = (brightness.max() ?? 0) - (brightness.min() ?? 0)
  #expect(range >= 18, "\(name) must be visible")
  #expect(brightness.reduce(0, +) < 70 * image.count, "\(name) must leave room for text")
  let moved = try render(at: 5.4)
  if shader == .circuitPulse {
    let active = moved.count { ($0 >> 8) & 255 > 112 }
    #expect(active > 30, "The whole board should never go dark between pulses")
  }
  #expect(zip(image, moved).count { $0 != $1 } > 100, "\(name) must move")
  let still = try render(at: 5.4, settings: ["speed": 0])
  #expect(image.elementsEqual(still), "\(name) must stop at speed 0")
  try #require(shader.parameters.count == 4)
  for parameter in shader.parameters.dropFirst() {
    let v =
      parameter.range.lowerBound == parameter.initial
      ? parameter.range.upperBound : parameter.range.lowerBound
    let modified = try render(at: 5.4, settings: [parameter.name: v])
    let changed = zip(moved, modified).count { $0 != $1 }
    #expect(changed > 10, "\(name) ignores \(parameter.name)")
  }
}
