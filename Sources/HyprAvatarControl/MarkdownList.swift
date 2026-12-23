import HyprIPC

/// The points of a slide and the content of a card that suits them.
struct MarkdownList {
  fileprivate struct Point {
    var text: String
    let isDone: Bool?
    var details: [String] = []
  }

  private var points: [Point] = []
  private var isNumbered = false
  private(set) var revealsPoints = false

  /// A point with a deeper indentation belongs to the one above it.
  mutating func add(_ text: String, marker: Character, isDone: Bool?, isDetail: Bool) {
    if isDetail, !points.isEmpty {
      points[points.count - 1].details.append(text)
      return
    }
    if points.isEmpty { isNumbered = !"-*+".contains(marker) }
    revealsPoints = revealsPoints || marker == "*"
    points.append(Point(text: text, isDone: isDone))
  }

  mutating func extend(_ text: String) {
    guard var point = points.popLast() else { return }
    if let detail = point.details.popLast() {
      point.details.append(detail + " " + text)
    } else {
      point.text += " " + text
    }
    points.append(point)
  }

  /// Tasks are steps, points with points of their own are columns and everything else is a list.
  var fields: Message {
    if points.isEmpty { return [:] }
    if points.contains(where: { $0.isDone != nil }) {
      return [
        "steps": points.map { ["text": $0.line, "state": $0.isDone == true ? "done" : "open"] }
      ]
    }
    if let columns { return ["columns": columns] }
    let items: Message = ["items": points.map(\.line)]
    return isNumbered ? items : items.merging(["bullets": true]) { $1 }
  }

  /// Numbers tell an order, which columns side by side would lose.
  private var columns: [Message]? {
    let fits =
      !isNumbered && Card.Column.range ~= points.count
      && points.allSatisfy { point in
        1...Card.Column.maxItems ~= point.details.count
          && 1...Card.Column.titleLimit ~= point.title.count
          && point.plainDetails.allSatisfy { 1...Card.Column.Point.limit ~= $0.count }
      }
    return fits ? points.map { ["title": $0.title, "items": $0.plainDetails] } : nil
  }
}

extension MarkdownList.Point {
  /// A colon at the end only announces the details.
  fileprivate var title: String {
    let plain = MarkdownText.plain(text)
    return !details.isEmpty && plain.hasSuffix(":") ? String(plain.dropLast()) : plain
  }
  fileprivate var plainDetails: [String] { details.map(MarkdownText.plain) }
  /// The point with its details in one line.
  fileprivate var line: String {
    details.isEmpty ? title : title + ": " + plainDetails.joined(separator: ", ")
  }
}
