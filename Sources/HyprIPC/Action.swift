import Foundation

package struct Action: Sendable {
  package let name: String
  package let fields: [String]
  package let description: String

  package init(_ name: String, _ fields: [String], _ description: String) {
    self.name = name
    self.fields = fields
    self.description = description
  }

  package var tool: String { name.replacingOccurrences(of: ".", with: "_") }
}
