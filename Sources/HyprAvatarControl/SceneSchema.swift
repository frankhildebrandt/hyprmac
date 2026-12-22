import HyprIPC

extension ScenePatch {
  /// Described for agents. The limits come from the same table that validates the values.
  static var schema: Message {
    let color: Message = ["type": "string", "pattern": colorPattern]
    let id: Message = ["type": "string", "pattern": idPattern]
    var spot = properties(Spot.numbers)
    spot["id"] = id
    spot["color"] = color
    var room = properties(Room.numbers)
    room["backdrop"] = color
    room["spots"] = [
      "type": "array", "maxItems": Room.maxSpots,
      "description": "Merged by ID. Omitted values stay as they are, new spots use defaults.",
      "items": object(spot, required: ["id"]),
    ]
    room["removeSpots"] = ["type": "array", "items": id]
    var schema = object(room)
    schema["description"] =
      "Changes to the room. Positions in metres, +x right, +y up, +z towards the audience. "
      + "Angles in degrees, duration in seconds."
    return schema
  }

  private static func properties<Root>(_ fields: [NumberField<Root>]) -> Message {
    Dictionary(uniqueKeysWithValues: fields.map { ($0.name, $0.schema) })
  }

  private static func object(_ properties: Message, required: [String] = []) -> Message {
    [
      "type": "object", "properties": properties, "required": required,
      "additionalProperties": false,
    ]
  }
}
