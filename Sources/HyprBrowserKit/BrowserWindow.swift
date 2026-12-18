import Foundation
import HyprBrowserControl

package struct BrowserPin: Codable, Equatable, Sendable {
  package let workspace: UUID
  package internal(set) var scope: PinScope
  package internal(set) var start: String
  package internal(set) var name: String?
  package internal(set) var icon: String?
  package internal(set) var isUnloaded = false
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
        || $0.pin?.name?.localizedCaseInsensitiveContains(query) == true
        || $0.pin?.start.localizedCaseInsensitiveContains(query) == true
    }
    return Array(matches.prefix(limit))
  }

  var windowPins: [BrowserTab] {
    groups.keys.sorted().flatMap { id in
      groups[id]?.tabs.filter { $0.pin?.scope == .window } ?? []
    }
  }

  /// Project pins into the visible list without copying them into another group.
  package var tabs: [BrowserTab] {
    windowPins.map(project) + (groups[workspace]?.localTabs ?? [])
  }

  private func project(_ tab: BrowserTab) -> BrowserTab {
    guard !tab.isWeb, tab.pin?.workspace != workspace else { return tab }
    var projection = tab
    projection.content = .protectedT3
    projection.endpoint = nil
    return projection
  }

  package var selectedTab: BrowserTab? {
    selection.flatMap { tab(ifVisible: $0) }
  }

  /// Targeted lookups do not need to sort or materialize the full tab strip.
  package func tab(ifVisible id: UUID) -> BrowserTab? {
    if let local = groups[workspace]?.tabs.first(where: { $0.id == id }) { return local }
    for (profile, group) in groups where profile != workspace {
      if let tab = group.tabs.first(where: { $0.id == id && $0.pin?.scope == .window }) {
        return project(tab)
      }
    }
    return nil
  }

  package var tabIDs: [UUID] { groups.values.flatMap { $0.tabs.map(\.id) } }
  package var retainedTabIDs: [UUID] {
    groups.values.flatMap { group in
      group.tabs.compactMap { $0.pin?.isUnloaded == true ? nil : $0.id }
    }
  }
  package var selection: UUID? {
    groups[workspace]?.sharedSelection ?? groups[workspace]?.selection
  }
}

struct TabGroup: Equatable, Sendable {
  var tabs: [BrowserTab] = []
  var selection: UUID?
  var sharedSelection: UUID?

  var localTabs: [BrowserTab] {
    tabs.filter { $0.pin?.scope == .workspace } + tabs.filter { $0.pin == nil }
  }
}
