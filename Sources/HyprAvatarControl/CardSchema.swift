import HyprIPC

extension Card {
  static var schema: Message {
    let unit = text(24, "Such as % or km")
    let entry = object(["label": text(40), "value": ["type": "number"]], ["label", "value"])
    let row: Message = [
      "type": "array", "items": ["type": "string", "maxLength": Table.cellLimit], "minItems": 1,
      "maxItems": Table.maxColumns,
    ]
    var schema = object([
      "label": text(60, "Short line above the title"), "title": text(120),
      "text": text(500, "Alone a quote, below other content a caption"),
      "items": [
        "type": "array", "items": text(160), "minItems": 1, "maxItems": maxItems,
        "description": "A numbered list",
      ],
      "number": object(
        ["value": ["type": "number"], "unit": unit], ["value"], "One large number that counts up"),
      "chart": object(
        [
          "kind": ["type": "string", "enum": Chart.Kind.allCases.map(\.rawValue)],
          "values": ["type": "array", "items": entry, "minItems": 1, "maxItems": maxValues],
          "unit": unit,
        ], ["kind", "values"], "Up to 12 bars, 24 points of a line or 8 shares of a ring"),
      "table": object(
        [
          "columns": row,
          "rows": ["type": "array", "items": row, "minItems": 1, "maxItems": Table.maxRows],
        ], ["rows"], "Rows with one text per column. Columns of numbers align to the right."),
      "code": [
        "type": "string",
        "description":
          "Source code in colours with up to \(maxLines) lines. focus and shown count its lines.",
      ],
      "timer": object(
        [
          "seconds": [
            "type": "number", "minimum": Timer.range.lowerBound, "maximum": Timer.range.upperBound,
          ]
        ],
        ["seconds"],
        "A countdown, for example for a break. At its end a pulse runs through the room."),
      "picture": [
        "type": "string", "pattern": "^/",
        "description":
          "Absolute path of a picture on this Mac. It stands to the right of the other parts.",
      ],
      "qr": text(
        maxLink, "A link that the audience opens with a camera. The stage draws the QR code."),
      "accent": ["type": "string", "pattern": "^#[0-9A-Fa-f]{6}$"],
    ])
    schema["description"] =
      "A slide from text and values. Use at most one of " + contents + "."
    return schema
  }

  private static func text(_ limit: Int, _ description: String? = nil) -> Message {
    var schema: Message = ["type": "string", "minLength": 1, "maxLength": limit]
    schema["description"] = description
    return schema
  }

  private static func object(
    _ properties: Message, _ required: [String] = [], _ description: String? = nil
  ) -> Message {
    var schema = ScenePatch.object(properties, required: required)
    schema["description"] = description
    return schema
  }
}
