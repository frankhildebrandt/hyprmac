import HyprIPC

extension DisplayPatch {
  static var schema: Message {
    var fields = ScenePatch.properties(Display.numbers)
    fields["file"] = PictureFile.schema
    fields["card"] = Card.schema
    fields["shown"] = [
      "type": "integer", "minimum": 0, "maximum": Card.maxValues,
      "description": "How many entries of the card are visible. Raise it while you talk.",
    ]
    fields["focus"] = [
      "type": "integer", "minimum": 0, "maximum": Card.maxValues,
      "description":
        "The entry of the card that the figure points at, counted from 1. 0 ends that.",
    ]
    fields["side"] = [
      "type": "string", "enum": Display.Side.allCases.map(\.rawValue),
      "description": "Seen from the audience. By default the side without props.",
    ]
    fields["size"] = [
      "type": "string", "enum": Display.Size.allCases.map(\.rawValue),
      "description": "large turns the display into a wall for a talk.",
    ]
    fields["transition"] = [
      "type": "string", "enum": Display.Transition.allCases.map(\.rawValue),
      "description": "How a different slide arrives. dissolve by default.",
    ]
    var point = ScenePatch.object(
      ScenePatch.properties(Display.Point.numbers), required: ["x", "y"])
    point["type"] = ["object", "null"]
    point["description"] =
      "The middle of a detail and optionally its size, as shares of the whole slide from the top "
      + "left. The figure points at it and it lights up. null ends that."
    fields["point"] = point
    var schema = ScenePatch.object(fields)
    schema["description"] =
      "A new slide or another detail of the shown one. Use file for a picture or card for text and "
      + "values that the stage draws and animates. The same card with other values moves to them. zoom enlarges the slide around the point. "
      + "Omitted values stay as they are, a different slide starts complete and without a detail."
    return schema
  }
}

extension Card {
  static var schema: Message {
    let unit = text(24, "Such as % or km")
    let entry = object(["label": text(40), "value": ["type": "number"]], ["label", "value"])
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
      "accent": ["type": "string", "pattern": "^#[0-9A-Fa-f]{6}$"],
    ])
    schema["description"] =
      "A slide from text and values. Use at most one of items, number and chart."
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
