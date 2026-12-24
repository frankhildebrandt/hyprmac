import HyprIPC

extension Card {
  /// Rows of signs, for example what has been checked where, or what runs on which system.
  package struct Matrix: Codable, Equatable, Sendable {
    package enum Cell: String, CaseIterable, Codable, Sendable { case yes, partial, no, open, none }

    static let maxRows = 16
    static let maxColumns = 8
    static let columnLimit = 24

    package struct Row: Codable, Equatable, Sendable {
      static let textLimit = 60

      package let text: String
      package fileprivate(set) var cells: [Cell]

      /// Missing cells at the end stay empty.
      init(_ value: Any, width: Int) throws {
        var fields = try ObjectFields(value, in: "rows")
        text = try fields.required("text", limit: Self.textLimit)
        let cells = try Card.list(
          "cells", 1...Matrix.maxColumns, fields.take("cells") ?? [], Matrix.cell)
        try fields.finish()
        guard cells.count <= width else {
          throw CommandError("\(text) has more cells than there are columns")
        }
        self.cells = cells + Array(repeating: .none, count: width - cells.count)
      }
    }

    package let columns: [String]
    package private(set) var rows: [Row]

    init(_ value: Any) throws {
      var fields = try ObjectFields(value, in: "matrix")
      let columns = try Card.list(
        "columns", 1...Self.maxColumns, fields.take("columns") ?? [], Self.column)
      self.columns = columns
      rows = try Card.list("rows", 1...Self.maxRows, fields.take("rows") ?? []) {
        try Row($0, width: columns.count)
      }
      try fields.finish()
    }

    private static func column(_ value: Any) throws -> String {
      guard let name = value as? String, 1...columnLimit ~= name.count else {
        throw CommandError(
          "Expected columns of matrix as texts of 1 to \(columnLimit) characters")
      }
      return name
    }

    private static func cell(_ value: Any) throws -> Cell {
      guard let cell = (value as? String).flatMap(Cell.init(rawValue:)) else {
        let known = Cell.allCases.map(\.rawValue).joined(separator: ", ")
        throw CommandError("Expected cells as some of \(known)")
      }
      return cell
    }

    var withoutLiveParts: Self {
      var matrix = self
      for index in rows.indices { matrix.rows[index].cells = [] }
      return matrix
    }

    static var schema: Message {
      let cell: Message = ["type": "string", "enum": Cell.allCases.map(\.rawValue)]
      let row = object(
        ["text": Card.text(Row.textLimit), "cells": list(1...maxColumns, cell)], ["text", "cells"])
      return object(
        [
          "columns": list(
            1...maxColumns, Card.text(columnLimit),
            "Such as Tests, Lab, Production or macOS, Windows, Linux"),
          "rows": list(1...maxRows, row),
        ], ["columns", "rows"],
        "What has been checked or what is supported. yes is a tick, partial half a disc, no a cross, open an empty ring for not checked yet, none a dash for does not apply. Never show yes for something that nobody has checked. Up to 8 rows stay large. Send the card again when a cell changes."
      )
    }
  }
}
