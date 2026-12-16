import CoreGraphics
import Foundation

struct Animation: Codable {
  static let correction = Animation(layout: 0, move: 0, resize: 0)

  var layout = 300
  var move = 180
  var resize = 250
  var curve = [0.25, 0.1, 0.25, 1]

  func duration(_ from: CGRect, _ to: CGRect) -> Int {
    if from.size == to.size { return move }
    return from.origin == to.origin ? resize : layout
  }

  func frame(_ from: CGRect, _ to: CGRect, progress: Double) -> CGRect {
    if progress <= 0 { return from }
    if progress >= 1 { return to }
    func cubic(_ t: Double, _ a: Double, _ b: Double) -> Double {
      let u = 1 - t
      return 3 * t * u * (u * a + t * b) + t * t * t
    }
    var lower = 0.0
    var upper = 1.0
    for _ in 0..<20 {
      let mid = (lower + upper) / 2
      if cubic(mid, curve[0], curve[2]) < progress { lower = mid } else { upper = mid }
    }
    let fraction = cubic((lower + upper) / 2, curve[1], curve[3])
    func mix(_ a: Double, _ b: Double) -> Double { (a + fraction * (b - a)).rounded() }
    return CGRect(
      x: mix(from.minX, to.minX), y: mix(from.minY, to.minY),
      width: mix(from.width, to.width), height: mix(from.height, to.height))
  }
}
