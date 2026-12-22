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

  static func properties<Root>(_ fields: [NumberField<Root>]) -> Message {
    Dictionary(uniqueKeysWithValues: fields.map { ($0.name, $0.schema) })
  }

  static func object(_ properties: Message, required: [String] = []) -> Message {
    [
      "type": "object", "properties": properties, "required": required,
      "additionalProperties": false,
    ]
  }
}

extension PropPatch {
  static var schema: Message {
    var fields = ScenePatch.properties(Prop.numbers)
    fields["id"] = ["type": "string", "pattern": ScenePatch.idPattern]
    fields["addon"] = [
      "type": "string", "pattern": AddonManifest.idPattern,
      "description": "The installed prop to place. Defaults to the ID.",
    ]
    var schema = ScenePatch.object(fields, required: ["id"])
    schema["description"] =
      "A prop by its own ID. Omitted values stay as they are. Positions in metres, yaw in degrees."
    return schema
  }
}
