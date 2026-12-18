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
  package internal(set) var preferredMode: BrowserMode?
  var groups: [UUID: TabGroup] = [:]

  package func matching(_ query: String, limit: Int = .max) -> [BrowserTab] {
    if query.isEmpty { return Array(tabs.prefix(limit)) }
    let matches = tabs.lazy.filter {
      $0.title.localizedCaseInsensitiveContains(query)
        || $0.address.localizedCaseInsensitiveContains(query)
    }
    return Array(matches.prefix(limit))
  }

  package var tabs: [BrowserTab] { groups[workspace]?.tabs ?? [] }
  package var tabIDs: [UUID] { groups.values.flatMap { $0.tabs.map(\.id) } }
  package var selection: UUID? { groups[workspace]?.selection }
}

struct TabGroup: Equatable, Sendable {
  var tabs: [BrowserTab] = []
  var selection: UUID?
}
