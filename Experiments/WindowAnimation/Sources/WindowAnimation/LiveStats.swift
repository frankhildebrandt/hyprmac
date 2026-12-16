import CoreGraphics
import Foundation

struct LiveStats {
  var writes = Array(repeating: [Double](), count: 3)
  var timeouts = [0, 0, 0]
  var late = [0.0, 0.0, 0.0]
  private var ticks: [Double] = []
  private var samples = Array(repeating: Set<CGRect>(), count: 3)

  mutating func record(now: Double, observed: [CGRect]) {
    ticks.append(now)
    for i in observed.indices { samples[i].insert(observed[i]) }
  }

  func report(name: String, windows: [LiveWindow], targets: [CGRect]) -> Bool {
    let intervals = zip(ticks.dropFirst(), ticks).map { ($0 - $1) * 1000 }
    print("\(name): ticks=\(ticks.count) interval_p95_ms=\(p95(intervals))")
    var reached = true
    for i in windows.indices {
      let id = windows[i].id
      guard let actual = windows[i].observed else { return false }
      let error = actual.frameError(to: targets[i])
      if error > 1 { reached = false }
      print(
        "  \(id) writes=\(writes[i].count) apply_p95_ms=\(p95(writes[i])) "
          + String(format: "late_ms=%.2f ", late[i])
          + "timeouts=\(timeouts[i]) distinct_bounds=\(samples[i].count) error_pt=\(error)"
      )
    }
    return reached
  }
}

func p95(_ samples: [Double]) -> String {
  guard !samples.isEmpty else { return "n/a" }
  let index = Int(ceil(Double(samples.count) * 0.95)) - 1
  return String(format: "%.2f", samples.sorted()[index])
}
