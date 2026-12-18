import Foundation

package struct Action: Sendable {
  package let name: String
  package let fields: [String]
  package let description: String
  package let stringFields: Set<String>

  package init(
    _ name: String, _ fields: [String], _ description: String, stringFields: Set<String> = []
  ) {
    self.name = name
    self.fields = fields
    self.description = description
    self.stringFields = stringFields
  }

  package var tool: String { name.replacingOccurrences(of: ".", with: "_") }
}
