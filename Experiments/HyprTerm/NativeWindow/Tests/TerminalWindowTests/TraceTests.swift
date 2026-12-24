import Foundation
import TerminalWindow
import Testing

@Test func harmonographPassesThroughTheCurvedPathAtFullResolution() throws {
  let target = try testTexture(width: 1280, height: 800)
  let pipeline = try BackgroundPipeline(device: target.device)
  let style = ShaderStyle(shader: .harmonograph, opacity: 1, settings: ["frequency_ratio": 3])
  let pixels = try renderPixels(pipeline, into: target, at: 0, style: style)

  // Sample the continuous pendulum path between the renderer's control points.
  let misses = (0..<16).count { i in
    let x = (Double(i) + 0.5) * Double.pi / 16
    let size = 800 * exp(-x * 0.024)
    let column = 640 + (0.53 * sin(x) + 0.084 * sin(2.07 * x)) * size
    let row = 400 - (0.348 * sin(3 * x) + 0.084 * cos(1.64 * x)) * size
    let pixel = pixels[Int(row) * target.width + Int(column)]
    return (pixel >> 16 & 255) < 110
  }
  #expect(misses == 0)
}
