import HyprIPC

/// Something that a prop can do. Its last values are the state that the stage draws.
package struct AddonFunction: Equatable, Sendable {
  static let maxParameters = 16
  package let description: String
  package internal(set) var parameters: [String: AddonParameter]

  init(_ name: String, _ fields: Message) throws {
    try Manifest.expect(fields, only: ["description", "parameters"], in: name)
    guard let description = fields["description"] as? String, !description.isEmpty else {
      throw CommandError("The function \(name) needs a description")
    }
    self.description = description
    let entries = try Manifest.objects(fields["parameters"], in: name + ".parameters")
    guard entries.count <= Self.maxParameters else {
      throw CommandError("Function \(name) has more than \(Self.maxParameters) parameters")
    }
    parameters = try Dictionary(
      uniqueKeysWithValues: entries.map { ($0, try AddonParameter($0, $1)) })
  }

  /// Whether values from an earlier version or run still fit this declaration.
  func accepts(_ values: [String: AddonValue]) -> Bool {
    Set(values.keys) == Set(parameters.keys)
      && values.allSatisfy { parameters[$0]?.accepts($1) == true }
  }

  package var defaults: [String: AddonValue] { parameters.mapValues(\.standard) }

  /// Check the values of a call. Omitted ones stay as they are, like in a scene change.
  package func values(_ json: String, keeping last: [String: AddonValue]) throws
    -> [String: AddonValue]
  {
    var values = last
    for (name, value) in try Self.decode(json) {
      guard let parameter = parameters[name] else {
        let known = parameters.keys.sorted().joined(separator: ", ")
        throw CommandError("Unknown parameter \(name). Expected: \(known)")
      }
      guard let value = AddonValue(value), parameter.accepts(value) else {
        throw CommandError("Expected \(name) as \(parameter.expectation)")
      }
      values[name] = value
    }
    return values
  }

  @discardableResult
  static func decode(_ json: String, kibibytes: Int = 16) throws -> Message {
    guard json.utf8.count <= kibibytes << 10, let values = try? Wire.decode(json) else {
      throw CommandError("Expected the values as a JSON object of up to \(kibibytes) KiB")
    }
    return values
  }
}
