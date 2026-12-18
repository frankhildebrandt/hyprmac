import Foundation

package struct Samples {
  package let values: [Duration]

  package init(_ values: [Duration]) {
    self.values = values
  }

  /// Return the nearest rank, converting from one-based rank to a zero-based array index.
  package func percentile(_ percent: Int) -> Duration {
    precondition(!values.isEmpty && (1...100).contains(percent))
    return values.sorted()[(values.count * percent - 1) / 100]
  }
}

extension Duration {
  var milliseconds: String {
    let (seconds, attoseconds) = components
    return String(format: "%.6f", Double(seconds) * 1000 + Double(attoseconds) / 1e15)
  }
}

extension Samples: CustomStringConvertible {
  package var description: String {
    "n=\(values.count) p50=\(percentile(50).milliseconds) ms p95=\(percentile(95).milliseconds) ms"
  }
}
