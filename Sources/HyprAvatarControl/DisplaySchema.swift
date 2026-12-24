import HyprIPC

extension DisplayPatch {
  static var schema: Message {
    var fields = ScenePatch.properties(Display.numbers)
    fields["file"] = PictureFile.schema
    fields["loop"] = ["type": "boolean", "description": "Play the movie again and again."]
    fields["card"] = Card.schema
    fields["shown"] = [
      "type": "integer", "minimum": 0, "maximum": Card.maxEntries,
      "description":
        "How many entries of the card are visible: items, tiles, steps, columns, rows, nodes, events, lines of code, pictures or values of a chart, in their order. Raise it while you talk.",
    ]
    fields["focus"] = [
      "type": "integer", "minimum": 0, "maximum": Card.maxEntries,
      "description":
        "The entry of the card that the figure points at, counted from 1 like shown. 0 ends that.",
    ]
    fields["side"] = [
      "type": "string", "enum": Display.Side.allCases.map(\.rawValue),
      "description": "Seen from the audience. By default the side without props.",
    ]
    fields["size"] = [
      "type": "string", "enum": Display.Size.allCases.map(\.rawValue),
      "description":
        "normal beside the figure, large as a wall for a talk, cinema as the largest one. It fills the picture and the figure is small.",
    ]
    fields["projection"] = Display.projectionSchema
    fields["transition"] = Display.transitionSchema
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
      + "values that the stage draws and animates. zoom enlarges the slide around the point. "
      + "Omitted values stay as they are, a different slide starts complete and without a detail."
    return schema
  }
}

extension Display {
  static var projectionSchema: Message {
    [
      "type": "string", "enum": Projection.allCases.map(\.rawValue),
      "description":
        "Only when the glass opens. unfold ripples out for a welcome, scan builds light rows from below for data, "
        + "tiles joins groups of panes for diagrams, line expands a thin horizontal beam for a quiet title. "
        + "Rotates automatically. A slide can override the deck.",
    ]
  }

  static var transitionSchema: Message {
    [
      "type": "string", "enum": Transition.allCases.map(\.rawValue),
      "description":
        "Between slides on open glass. dissolve blends photos (default), wipe sweeps across comparisons, "
        + "slide pushes the page for a sequence, cut switches instantly for precise timing. "
        + "A slide can override the deck.",
    ]
  }
}
