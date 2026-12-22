import Foundation

/// Keep only the peak level of each 1/30-second interval, independent of packet size.
package struct VoiceTrace {
  package private(set) var levels = [Double](repeating: 0, count: 45)
  private var last: Int?

  package init() {}

  package mutating func record(_ level: Double, at time: TimeInterval) {
    let tick = Int(time * 30)
    let count = min(levels.count, max(0, tick - (last ?? tick)))
    if count > 0 {
      levels.removeFirst(count)
      levels.append(contentsOf: repeatElement(0, count: count))
    }
    last = tick
    levels[levels.endIndex - 1] = max(levels.last ?? 0, level)
  }
}

package enum Waveform {
  package static func bars(level: Double, time: Double, reduceMotion: Bool) -> [Double] {
    let t = reduceMotion ? 0 : time
    let gain = 0.13 + min(1, max(0, level)) * 0.8
    return (0...58).map { i in
      let x = Double(i) / 58
      let envelope = pow(sin(x * .pi), 0.65)
      let swell = abs(sin(13 * x - 3.2 * t)) * 0.48
      let detail = abs(cos(61 * x + 5.7 * t)) * 0.32
      return 0.07 + gain * envelope * (0.2 + swell + detail)
    }
  }
}
