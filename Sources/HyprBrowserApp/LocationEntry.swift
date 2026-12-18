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
  package var input: String {
    didSet { selection = nil }
  }
  package var selection: UUID?
}

extension BrowserScene {
  var activeConnection: T3Connection? { connections?.profiles[window.workspace] }

  var threadMatches: [T3Match] {
    guard let location, !location.text.isEmpty, location.webThread == nil,
      !BrowserAddress.containsThreadLink(location.input), let connection = activeConnection,
      connection.capabilities != nil
    else { return [] }
    return connection.search.matches(location.input)
  }

  var selectedLocationID: UUID? {
    guard let location else { return nil }
    return location.selection ?? (location.threadsOnly ? threadMatches.first?.id : nil)
  }

  package var locationMatches: [BrowserTab] {
    guard let location, !location.threadsOnly else { return [] }
    guard location.webThread == nil, !BrowserAddress.containsThreadLink(location.input) else {
      return []
    }
    return window.matching(location.input.trimmingCharacters(in: .whitespacesAndNewlines), limit: 6)
  }

  package func moveLocation(by step: Int) {
    var options: [UUID?] = location?.threadsOnly == true ? [] : [nil]
    options += locationMatches.map(\.id)
    options += threadMatches.map(\.id)
    guard let index = options.firstIndex(of: selectedLocationID) else { return }
    location?.selection = options[(index + step + options.count) % options.count]
  }

  package func connectForSearch(_ endpoint: String, from id: UUID) {
    guard let location, location.id == id, SearchEngine.threadQuery(location.input) != nil else {
      return
    }
    perform(.connectT3, endpoint)
  }

  func refreshThreads() {
    guard location != nil, let connection = activeConnection else { return }
    connection.search.refresh(on: connection)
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
    if let dedicated, (try? ThreadLink.parse(input)) != nil {
      location = nil
      return perform(.openT3, dedicated ? "window" : "tab", input)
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
