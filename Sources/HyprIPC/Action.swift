import Foundation

package struct Action: Equatable, Sendable {
  package let name: String
  package let fields: [String]
  package let description: String
  package let stringFields: Set<String>
  /// Explicit field schemas take precedence over string declarations and default types.
  package let schemas: [String: String]
  package let fromCatalog: Bool
  private let choices: [String: [String]]

  package init(
    _ name: String, _ fields: [String], _ description: String, stringFields: Set<String> = [],
    schemas: [String: String] = [:], choices: [String: [String]] = [:], fromCatalog: Bool = false
  ) {
    self.name = name
    self.fields = fields
    self.description = description
    self.stringFields = stringFields
    self.schemas = schemas
    self.fromCatalog = fromCatalog
    self.choices = choices
  }

  package var tool: String { name.replacingOccurrences(of: ".", with: "_") }

  package var properties: Message {
    var properties: Message = [:]
    for field in fields {
      if let schema = schemas[field] {
        properties[field] = try? Wire.decode(schema)
      } else if let values = choices[field] {
        properties[field] = ["type": "string", "enum": values] as Message
      } else if stringFields.contains(field) {
        properties[field] = ["type": "string"]
      } else {
        properties[field] = Self.property(field)
      }
    }
    return properties
  }

  private static func property(_ field: String) -> Message {
    switch field {
    case "enabled", "floating": ["type": "boolean"]
    case "ratio", "x", "y", "width", "height": ["type": "number"]
    case "offset": ["type": "integer", "minimum": 0]
    case "points": ["type": "integer", "minimum": 2]
    case "monitor":
      ["type": "string", "description": "main, portrait or a display UUID from desktop_status"]
    default: ["type": "string"]
    }
  }
}
