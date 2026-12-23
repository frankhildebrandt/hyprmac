extension Card.Chart.Kind {
  /// Tells an agent which chart answers its question. One line of at most 1024 bytes, as clients reject longer texts.
  static var help: String {
    allCases.map { "\($0.rawValue) (up to \($0.limit) \($0.entries)): \($0.purpose)." }
      .joined(separator: " ")
  }

  private var entries: String {
    switch self {
    case .bars, .waterfall: "bars"
    case .line, .scatter: "points"
    case .ring: "parts"
    case .heatmap: "rows"
    case .funnel: "steps"
    }
  }

  /// When to choose this chart, and which one fits better otherwise. Details belong to the fields of the chart.
  private var purpose: String {
    switch self {
    case .bars: "compare amounts, for a course over many dates take line"
    case .line: "a course over time, for a few separate things take bars"
    case .ring: "parts of one whole as plain amounts, never negative, otherwise take bars"
    case .waterfall: "changes that lead from one amount to another, for shares take ring"
    case .heatmap: "a grid such as days and hours in colours, for exact reading take a table"
    case .funnel:
      "how many remain from step to step, never negative, for gains and losses take waterfall"
    case .scatter:
      "whether two numbers of every entry belong together and which entry is odd, for a course take line"
    }
  }
}
