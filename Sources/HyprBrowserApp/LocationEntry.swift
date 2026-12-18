import Foundation
import HyprBrowserControl
import HyprBrowserKit
import HyprT3

package struct LocationEntry: Identifiable {
  package let id = UUID()
  let target: LocationTarget
  var text: String { input.trimmingCharacters(in: .whitespacesAndNewlines) }
  var webThread: T3WebThread? { T3WebThread(link: text) }
  package var input: String {
    didSet { selection = nil }
  }
  package var selection: UUID?
}

extension BrowserScene {
  package var locationMatches: [BrowserTab] {
    guard let location, SearchEngine.threadQuery(location.input) == nil else { return [] }
    guard location.webThread == nil, !BrowserAddress.containsThreadLink(location.input) else { return [] }
    return window.matching(location.input.trimmingCharacters(in: .whitespacesAndNewlines), limit: 6)
  }

  package func moveLocation(by step: Int) {
    let options: [UUID?] = [nil] + locationMatches.map(\.id)
    let index = options.firstIndex(of: location?.selection) ?? 0
    location?.selection = options[(index + step + options.count) % options.count]
  }

  package func connectForSearch(_ endpoint: String, from id: UUID) {
    guard let location, location.id == id, SearchEngine.threadQuery(location.input) != nil else {
      return
    }
    perform(.connectT3, endpoint)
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
  }

  package func submitLocation(dedicated: Bool? = nil) {
    guard let entry = location else { return }
    if let id = entry.selection {
      guard locationMatches.contains(where: { $0.id == id }) else { return }
      location = nil
      return perform(.select, id.uuidString)
    }
    let input = entry.input.trimmingCharacters(in: .whitespacesAndNewlines)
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
