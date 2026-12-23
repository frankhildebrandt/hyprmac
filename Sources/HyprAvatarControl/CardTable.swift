import Foundation
import HyprIPC

extension Card {
  /// Rows of short texts below an optional heading for each column. Every row has the same length.
  package struct Table: Codable, Equatable, Sendable {
    static let maxRows = 8
    static let maxColumns = 6
    static let cellLimit = 80

    package let columns: [String]?
    package let rows: [[String]]

    init(_ value: Any) throws {
      var fields = try ObjectFields(value, in: "table")
      let columns = try fields.take("columns").map { try Self.row($0, "columns") }
      guard let list = fields.take("rows") as? [Any], 1...Self.maxRows ~= list.count else {
        throw CommandError("Expected rows of table as a list of 1 to \(Self.maxRows) rows")
      }
      let rows = try list.map { try Self.row($0, "rows") }
      try fields.finish()
      let width = columns?.count ?? rows.map(\.count).max() ?? 0
      guard rows.allSatisfy({ $0.count <= width }) else {
        throw CommandError("A row of the table has more cells than there are columns")
      }
      self.columns = columns
      self.rows = rows.map { $0 + Array(repeating: "", count: width - $0.count) }
    }

    private static func row(_ value: Any, _ name: String) throws -> [String] {
      guard let cells = value as? [String], 1...maxColumns ~= cells.count,
        cells.allSatisfy({ $0.count <= cellLimit })
      else {
        throw CommandError(
          "Expected \(name) of table with 1 to \(maxColumns) texts of up to \(cellLimit) characters each"
        )
      }
      return cells
    }
  }

  /// Counts down from the moment the card appears.
  package struct Timer: Codable, Equatable, Sendable {
    static let range = 1.0...86_400

    package let seconds: Double

    init(_ value: Any) throws {
      var fields = try ObjectFields(value, in: "timer")
      guard let seconds = try fields.optionalNumber("seconds", in: Self.range) else {
        throw CommandError("Expected seconds of timer")
      }
      try fields.finish()
      self.seconds = seconds
    }
  }

  static let maxLines = 20
  static let maxLineLength = 100

  /// Plain text with at most one screen of lines. Tabs become two spaces.
  static func code(_ value: Any) throws -> String {
    let text = (value as? String)?.replacing("\r\n", with: "\n").replacing("\t", with: "  ")
    let lines = text?.trimmingCharacters(in: .newlines).split(
      separator: "\n", omittingEmptySubsequences: false)
    guard let lines, lines.contains(where: { !$0.isEmpty }), lines.count <= maxLines,
      lines.allSatisfy({ $0.count <= maxLineLength })
    else {
      throw CommandError(
        "Expected code as a text with 1 to \(maxLines) lines of up to \(maxLineLength) characters")
    }
    return lines.joined(separator: "\n")
  }
}
