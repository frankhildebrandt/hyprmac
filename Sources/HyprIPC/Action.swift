import Foundation

package struct Action: Sendable {
  package let name: String
  package let fields: [String]
  package let description: String
  package let stringFields: Set<String>
  /// JSON schemas for fields that need more than a plain type. These fields also accept objects.
  package let schemas: [String: String]

  package init(
    _ name: String, _ fields: [String], _ description: String, stringFields: Set<String> = [],
    schemas: [String: String] = [:]
  ) {
    self.name = name
    self.fields = fields
    self.description = description
    self.stringFields = stringFields
    self.schemas = schemas
  }

  package var tool: String { name.replacingOccurrences(of: ".", with: "_") }
}
