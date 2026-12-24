import Foundation
import HyprBrowserControl
import HyprBrowserKit
import HyprT3

package struct LocationEntry: Identifiable {
  package let id = UUID()
  let target: LocationTarget
  var text: String { input.trimmingCharacters(in: .whitespacesAndNewlines) }
  var threadsOnly: Bool { SearchEngine.threadQuery(input) != nil }
  var webThread: T3WebThread? { T3WebThread(link: text) }
  var canOpenNatively: Bool { (try? ThreadLink.parse(text)) != nil }
  package var input: String {
    didSet { selection = nil }
  }
  package var selection: UUID?
  var desktop: T3Desktop?
  var checkingDesktop = false
}

extension BrowserScene {
  var activeConnection: T3Connection? { connections?.byProfile[window.workspace] }

  var searchConnection: T3Connection? {
    guard let desktop = location?.desktop, let connection = activeConnection,
      connection.matches(desktop)
    else { return nil }
    return connection
  }

  var threadMatches: [T3Match] {
    guard let location, !location.text.isEmpty,
      location.threadsOnly || !SearchEngine.isThreadInput(location.text),
      let connection = searchConnection,
      connection.capabilities != nil
    else { return [] }
    return connection.search.matches(location.input)
  }

  var selectedLocationID: UUID? {
    guard let location else { return nil }
    return location.selection ?? (location.threadsOnly ? threadMatches.first?.id : nil)
  }

  package var locationMatches: [BrowserTab] {
    guard let location, !SearchEngine.isThreadInput(location.text) else { return [] }
    return window.matching(location.text, limit: 6)
  }

  package func moveLocation(by step: Int) {
    var options: [UUID?] = location?.threadsOnly == true ? [] : [nil]
    options += locationMatches.map(\.id)
    options += threadMatches.map(\.id)
    guard !options.isEmpty else { return }
    let index = options.firstIndex(of: selectedLocationID) ?? (step > 0 ? -1 : 0)
    location?.selection = options[(index + step + options.count) % options.count]
  }

  func connectForSearch(from id: UUID) async {
    let connection = activeConnection
    guard let entry = location, entry.id == id, entry.threadsOnly, !entry.checkingDesktop,
      let desktop = entry.desktop, let connections,
      connection === searchConnection, connection?.capabilities == nil, connection?.busy != true,
      selected?.content != .protectedT3
    else { return }
    location?.checkingDesktop = true
    let current = await connections.discover()
    guard location?.id == id else { return }
    location?.checkingDesktop = false
    location?.desktop = current
    guard current == desktop, entry.input == location?.input, connection === activeConnection,
      selected?.content != .protectedT3
    else { return }
    perform(.connectT3, desktop.endpoint.absoluteString, verified: desktop)
  }

  func disconnectForSearch(_ connection: T3Connection, from id: UUID) {
    guard let location, location.id == id, location.threadsOnly, activeConnection === connection
    else { return }
    perform(.disconnectT3)
  }

  func refreshThreads() {
    guard let entry = location, !entry.checkingDesktop, let connections,
      activeConnection != nil || entry.threadsOnly
    else { return }
    location?.checkingDesktop = true
    location?.desktop = nil
    Task { [weak self] in
      let desktop = await connections.discover()
      guard let self, self.location?.id == entry.id else { return }
      self.location?.desktop = desktop
      self.location?.checkingDesktop = false
      if let desktop { self.searchConnection?.refreshSearch(on: desktop) }
    }
  }

  package func showLocation(_ target: LocationTarget?) {
    guard let target else {
      location = nil
      return
    }
    editing = false
    nameEntry = nil
    pinEntry = nil
    notice = nil
    location = LocationEntry(target: target, input: target == .current ? displayedAddress : "")
    refreshThreads()
  }

  package func submitLocation(dedicated: Bool? = nil) {
    guard let entry = location else { return }
    if let id = selectedLocationID {
      if threadMatches.contains(where: { $0.id == id }) {
        location = nil
        return perform(.openWebT3, entry.target.rawValue, id.uuidString)
      }
      guard locationMatches.contains(where: { $0.id == id }) else { return }
      location = nil
      return perform(.select, id.uuidString)
    }
    guard !entry.threadsOnly else { return }
    let input = entry.text
    if entry.canOpenNatively && (dedicated != nil || entry.webThread == nil) {
      location = nil
      return perform(.openT3, dedicated == true ? "window" : "tab", input)
    }
    if entry.webThread != nil {
      location = nil
      return perform(.openWebT3, entry.target.rawValue, input)
    }
    guard dedicated == nil, (try? settings.searchEngine.resolve(input)) != nil else { return }
    location = nil
    perform(.openLocation, entry.target.rawValue, input)
  }
}
