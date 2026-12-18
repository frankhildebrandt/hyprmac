import Foundation

package struct BrowserTab: Codable, Equatable, Sendable {
  package internal(set) var id = UUID()
  package internal(set) var address: String
  package internal(set) var title = ""
}

package struct BrowserWindow: Equatable, Sendable {
  package internal(set) var id = UUID()
  package internal(set) var name: String?
  package internal(set) var isOpen = true
  package internal(set) var workspace: UUID
  var groups: [UUID: TabGroup] = [:]

  package var tabs: [BrowserTab] { groups[workspace]?.tabs ?? [] }
  package var selection: UUID? { groups[workspace]?.selection }
}

struct TabGroup: Equatable, Sendable {
  var tabs: [BrowserTab] = []
  var selection: UUID?
}
