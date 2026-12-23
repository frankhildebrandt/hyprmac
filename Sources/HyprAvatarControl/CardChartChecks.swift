import HyprIPC

extension Card.Chart {
  /// Not every kind can show everything.
  func check() throws {
    guard solid == nil || [.bars, .waterfall].contains(kind) else {
      throw CommandError("Only bars and a waterfall can be solid")
    }
    guard kind != .heatmap || series != nil else {
      throw CommandError("A heatmap needs series with the names of its columns")
    }
    guard stacked == nil || kind != .heatmap else {
      throw CommandError("A heatmap cannot be stacked")
    }
    guard series == nil || kind.maxSeries > 1 else {
      throw CommandError("A \(kind.rawValue) shows only one series")
    }
    try checkTotals()
    guard ![.ring, .funnel].contains(kind) || values.allSatisfy({ $0.value >= 0 }) else {
      throw CommandError("A \(kind.rawValue) shows only values from 0")
    }
    guard stacked == nil || series != nil else { throw CommandError("stacked needs series") }
    guard stacked == nil || values.allSatisfy({ $0.values?.allSatisfy { $0 >= 0 } ?? true })
    else { throw CommandError("Only values from 0 can be stacked") }
  }

  private func checkTotals() throws {
    guard kind == .waterfall else {
      guard values.allSatisfy({ $0.total == nil }) else {
        throw CommandError("Only a waterfall has a total")
      }
      return
    }
    guard values.first?.total == nil else {
      throw CommandError("A waterfall begins with a value, not with a total")
    }
  }
}
