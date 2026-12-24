import HyprIPC

extension Card {
  static var schema: Message {
    let unit = text(unitLimit, "Such as % or km")
    let row = list(1...Table.maxColumns, ["type": "string", "maxLength": Table.cellLimit])
    let point = object(
      ["text": text(Column.Point.limit), "rating": rating], ["text"],
      "A point with its own rating. Text alone takes the one of the column.")
    let path: Message = ["type": "string", "pattern": "^/"]
    var schema = object([
      "label": text(labelLimit, "Short line above the title"), "title": text(maxTitle),
      "text": text(
        textLimit,
        "Alone a quote, below other content a caption. Line breaks stay. A last line such as — Ada names the author of a quote."
      ),
      "lead": text(
        textLimit, "A sentence between the title and one of \(contents). Use text without them."),
      "items": list(1...maxItems, text(itemLimit), "A numbered list"),
      "bullets": ["type": "boolean", "description": "Dots instead of the numbers of items"],
      "number": object(
        ["value": ["type": "number"], "unit": unit], ["value"],
        #"One large number that counts up. For 75% use {"value":75,"unit":"%"}. Use tiles for several KPIs."#
      ),
      "chart": chart,
      "tiles": list(
        1...Tile.limit,
        object(
          [
            "label": text(Tile.labelLimit), "value": ["type": "number"], "unit": unit,
            "trend": ["type": "number", "description": "Change since last time, with an arrow"],
            "rating": rating,
            "history": list(2...Tile.historyLimit, ["type": "number"], "Earlier values as a line"),
          ], ["label", "value"]), "A dashboard with one value per tile"),
      "steps": list(
        1...Step.limit,
        object(
          [
            "text": text(Step.textLimit), "note": text(Step.noteLimit, "Such as a duration"),
            "state": ["type": "string", "enum": Step.State.allCases.map(\.rawValue)],
          ], ["text"]), "The progress of a job. Send the card again when a state changes."),
      "columns": list(
        Column.range,
        object(
          [
            "title": text(Column.titleLimit), "rating": rating,
            "items": list(1...Column.maxItems, ["anyOf": [text(Column.Point.limit), point]]),
          ], ["items"]), "A comparison side by side, such as before and after"),
      "decisions": Decision.schema,
      "board": Board.schema,
      "matrix": Matrix.schema,
      "changes": Change.schema,
      "song": Song.schema,
      "table": object(
        [
          "columns": row,
          "rows": list(1...Table.maxRows, row),
        ], ["rows"], "Rows with one text per column. Columns of numbers align to the right."),
      "flow": flow,
      "sequence": Sequence.schema,
      "timeline": timeline,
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
      "pictures": list(
        Picture.range,
        [
          "anyOf": [
            path,
            object(["file": path, "label": text(Picture.labelLimit, "Such as before")], ["file"]),
          ]
        ],
        "Absolute paths of pictures that stand side by side, such as before and after"),
      "picture": [
        "type": "string", "pattern": "^/",
        "description":
          "Absolute path of a picture on this Mac. It stands to the right of the other parts.",
      ],
      "qr": text(
        maxLink, "A link that the audience opens with a camera. The stage draws the QR code."),
      "accent": [
        "type": "string", "pattern": ScenePatch.colorPattern,
        "description": "Has no effect while a company design is on",
      ],
    ])
    schema["description"] =
      "A slide from text and values. Use at most one of " + contents
      + ". Send all fields of the card again to change it. As long as only values, dates, states, ratings, answers, lanes, cells of a matrix, notes of steps, tasks, boxes and events "
      + "or the caption differ, it stays and they move to the new ones, also from slide to slide of a talk. Any other change makes a new slide."
    return schema
  }

  private static var chart: Message {
    let funnel = Chart.Kind.funnel.range
    let scatter = Chart.Kind.scatter.range
    let entry = object(
      [
        "label": text(Chart.Entry.labelLimit), "value": ["type": "number"],
        "values": list(
          1...Chart.Kind.heatmap.maxSeries, ["type": "number"],
          "Instead of value, one number for each series"),
        "total": [
          "type": "boolean",
          "description": "Instead of value, the sum of a waterfall up to here",
        ],
      ], ["label"])
    return object(
      [
        "kind": [
          "type": "string", "enum": Chart.Kind.allCases.map(\.rawValue),
          "description": Chart.Kind.help,
        ],
        "values": list(
          1...Chart.Kind.line.limit, entry,
          "A waterfall begins with an amount, then every value is a change, negative for a loss. In a funnel a value is what remains at this step, and the share that goes on stands between the steps. In a heatmap every entry is a row, in a scatter a point. Crowded points lose their name. focus on a point always shows its name and both numbers."
        ),
        "unit": text(unitLimit, "Such as % or km. A scatter has its units in series."),
        "series": list(
          2...Chart.Kind.heatmap.maxSeries, text(Chart.seriesLimit),
          "Names of up to \(Chart.Kind.bars.maxSeries) bars or lines, such as this year and last year, of the columns of a heatmap, such as hours, or of the axes of a scatter: first to the right, then upwards. A third name stands for the size of the points, never negative. Each entry then has values."
        ),
        "stacked": [
          "type": "boolean",
          "description":
            "The parts of series add up: bars on top of each other with their sum, or areas for a line. Only for bars and line.",
        ],
        "solid": [
          "type": "boolean",
          "description":
            "Bars come out of the display as blocks of light in 3D, also with series or stacked. Only for bars and waterfall.",
        ],
      ], ["kind", "values"],
      "Use up to \(Chart.Kind.bars.limit) entries for bars, 2 to \(Chart.Kind.line.limit) points for a line "
        + "or up to \(Chart.Kind.ring.limit) nonnegative shares for a ring. Use series for grouped bars or multiple lines. "
        + "Start a waterfall with value, then add changes (negative for losses), e.g. from sales to profit. "
        + "For a running sum use total=true without value or values. "
        + "A heatmap requires series to name the columns and one row per entry, e.g. hours across days. "
        + "Each row supplies one number per column in values. "
        + "A funnel needs \(funnel.lowerBound) to \(funnel.upperBound) nonnegative values, one per stage. "
        + "A scatter plot takes \(scatter.lowerBound) to \(scatter.upperBound) points and requires series "
        + "with 2 or \(Chart.Kind.scatter.maxSeries) names for the x and y axes and optional point size. "
        + "Include units in the names and omit unit. Each point supplies values [x, y] or [x, y, size]. "
        + "The size must be nonnegative."
    )
  }

  private static var flow: Message {
    let node = object(
      [
        "id": text(Flow.Node.textLimit, "Links use it. Without it they use the text."),
        "text": text(Flow.Node.textLimit),
        "note": text(Flow.Node.noteLimit, "Such as a technology or a duration"),
        "shape": [
          "type": "string", "enum": Flow.Node.Shape.allCases.map(\.rawValue),
          "description": "round begins or ends, decision asks, store holds data",
        ],
        "rating": rating,
      ], ["text"])
    let link = object(
      [
        "from": text(Flow.Node.textLimit), "to": text(Flow.Node.textLimit),
        "text": text(Flow.Link.textLimit, "Such as yes or HTTPS"),
        "active": ["type": "boolean", "description": "Light runs along the link"],
      ], ["from", "to"])
    let fields = object(
      [
        "nodes": list(1...Flow.maxNodes, ["anyOf": [text(Flow.Node.textLimit), node]]),
        "links": list(0...Flow.maxLinks, link, "Without links every box leads to the next one."),
      ], ["nodes"])
    return [
      "anyOf": [
        fields,
        [
          "type": "string",
          "description":
            "A Mermaid flowchart starting with flowchart or graph. Use up to \(Flow.maxNodes) boxes "
            + "and \(Flow.maxLinks) arrows. Limit box labels and IDs to \(Flow.Node.textLimit) characters "
            + "each and arrow labels to \(Flow.Link.textLimit) characters. A box cannot link to itself. "
            + "The stage lays out its own boxes and arrows, ignoring direction, groups and colours. "
            + "For other Mermaid diagrams, render an image first and pass its path in display.file instead of a card.",
        ],
      ],
      "description":
        "Boxes and arrows for a process, a decision, a hierarchy or an architecture. The stage arranges them. Up to 8 boxes stay large. Send the card again when a note, a rating or active changes.",
    ]
  }

  private static var timeline: Message {
    let date: Message = ["type": "string", "pattern": Timeline.datePattern]
    let entry = object(
      [
        "text": text(Timeline.Entry.textLimit), "from": date,
        "to": date.merging([
          "description": "The last day, month or year of a period, which still belongs to it"
        ]) { $1 },
        "state": ["type": "string", "enum": Step.State.allCases.map(\.rawValue)],
        "note": text(Timeline.Entry.noteLimit, "Such as a place or a duration"),
      ], ["text", "from"])
    return object(
      [
        "entries": list(1...Timeline.limit, entry),
        "today": date.merging(["description": "Marks this date as today"]) { $1 },
      ], ["entries"],
      "Events on a line, for a history or a roadmap. With to in an entry a project plan with bars, and entries without to are milestones. The distances follow the dates. For something late, move to and say so in note. Dates are 2026, 2026-03 or 2026-03-14. Send the card again when a date or a state changes."
    )
  }

  static var rating: Message {
    ["type": "string", "enum": Rating.allCases.map(\.rawValue)]
  }

  static func list(
    _ range: ClosedRange<Int>, _ items: Message, _ description: String? = nil
  ) -> Message {
    var schema: Message = [
      "type": "array", "items": items, "minItems": range.lowerBound, "maxItems": range.upperBound,
    ]
    schema["description"] = description
    return schema
  }

  static func text(_ limit: Int, _ description: String? = nil) -> Message {
    var schema: Message = ["type": "string", "minLength": 1, "maxLength": limit]
    schema["description"] = description
    return schema
  }

  static func object(
    _ properties: Message, _ required: [String] = [], _ description: String? = nil
  ) -> Message {
    var schema = ScenePatch.object(properties, required: required)
    schema["description"] = description
    return schema
  }
}
