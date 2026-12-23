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
    room["backdrop"] = [
      "anyOf": [color, ["type": "string", "enum": [Room.holodeck]]],
      "description": "A colour, or holodeck for the empty grid without a photo.",
    ]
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

extension PhotoPatch {
  static var schema: Message {
    var fields = ScenePatch.properties(Photo.numbers)
    fields["file"] = PictureFile.schema
    var schema = ScenePatch.object(fields)
    schema["description"] =
      "A new photo or another crop of the shown one. x and y name the most important point from "
      + "the top left, 0 to 1. It stays in view when the window cuts the picture. "
      + "Omitted values stay as they are, a different photo starts in the middle."
    return schema
  }
}

extension DisplayPatch {
  static var schema: Message {
    var fields = ScenePatch.properties(Display.numbers)
    fields["file"] = PictureFile.schema
    fields["side"] = [
      "type": "string", "enum": Display.Side.allCases.map(\.rawValue),
      "description": "Seen from the audience. By default the side without props.",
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
      "A new slide or another detail of the shown one. zoom enlarges the slide around the point. "
      + "Omitted values stay as they are, a different slide starts complete and without a detail."
    return schema
  }
}
