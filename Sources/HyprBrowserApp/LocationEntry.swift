import Foundation
import HyprBrowserControl
import HyprBrowserKit

package struct LocationEntry: Identifiable {
  package let id = UUID()
  let target: LocationTarget
  package var input: String {
    didSet { selection = nil }
  }
  package var selection: UUID?
}

extension BrowserScene {
  package var locationMatches: [BrowserTab] {
    guard let location, SearchEngine.threadQuery(location.input) == nil else { return [] }
    guard !BrowserAddress.containsThreadLink(location.input) else { return [] }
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

  package func submitLocation(dedicated: Bool = false) {
    guard let entry = location else { return }
    if let id = entry.selection {
      guard locationMatches.contains(where: { $0.id == id }) else { return }
      location = nil
      return perform(.select, id.uuidString)
    }
    let input = entry.input.trimmingCharacters(in: .whitespacesAndNewlines)
    if (try? ThreadLink.parse(input)) != nil {
      location = nil
      return perform(.openT3, dedicated ? "window" : "tab", input)
    }
    guard !dedicated, (try? settings.searchEngine.resolve(input)) != nil else { return }
    location = nil
    perform(.openLocation, entry.target.rawValue, input)
  }
}
