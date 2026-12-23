extension Card.Chart.Kind {
  /// Tells an agent which chart answers its question.
  static var help: String {
    allCases.map { "\($0.rawValue): \($0.purpose) Takes up to \($0.limit) entries." }
      .joined(separator: "\n")
  }

  /// When to choose this chart, and which one fits better otherwise.
  private var purpose: String {
    switch self {
    case .bars:
      "Compare amounts, such as sales by region. With series several bars for each entry. For a course over many dates take line."
    case .line:
      "A course over time, such as visitors by day. With series several lines. For a few separate things take bars."
    case .ring:
      "Shares of one whole, with their sum in the middle. No values below 0. To compare amounts that are no parts of a whole take bars."
    case .waterfall:
      "How changes lead from one amount to another, such as from sales to profit. Every value is a change, negative for a loss, total shows a sum. For shares take ring."
    case .heatmap:
      "Where something stands out in a table of numbers, such as calls by day and hour. A row for every entry, a column for every series. For exact reading of a few numbers take the field table of the card."
    case .funnel:
      "How many go on from step to step, such as from visits to orders, with the share that goes on between the steps. Every value is what is left at this step, not a change. No values below 0. For gains and losses take waterfall."
    case .scatter:
      "Whether two numbers belong together and what stands out, such as price and rating of products. Every entry is a point. series names the axis to the right, the one upwards and, if points have a size, what it means. values holds these two or three numbers, sizes from 0. Units belong to the names. Crowded points lose their name until focus chooses them. For a course over time take line."
    }
  }
}
