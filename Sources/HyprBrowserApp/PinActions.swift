import Foundation
import HyprBrowserControl
import HyprBrowserKit

extension BrowserScene {
  package func setPinScope(_ scope: PinScope?, for tab: BrowserTab) {
    if let scope {
      perform(.pin, tab.id.uuidString, scope.rawValue)
    } else {
      perform(.unpin, tab.id.uuidString)
    }
  }

  func origin(of tab: BrowserTab) -> String? {
    guard let pin = tab.pin, pin.scope == .window else { return nil }
    return profiles.first { $0.id == pin.workspace }?.name ?? pin.workspace.uuidString
  }

  package func tabTitle(_ tab: BrowserTab) -> String {
    guard let owner = origin(of: tab) else { return tab.label }
    return String(localized: "\(tab.label) · \(owner)", comment: "Tab title and origin profile")
  }

  package var pinNavigationHint: String? {
    guard let pin = selected?.pin,
      let name = profiles.first(where: { $0.id == pin.workspace })?.name
    else { return nil }
    return String(
      localized: """
        Dieses Ziel liegt außerhalb des Pins. Öffne die Startseite als normalen Tab im Profil \
        „\(name)“, melde dich bei Bedarf dort an und lade den Pin neu.
        """)
  }

  package func openPinStart() {
    guard let tab = selected, tab.pin != nil else { return }
    perform(.openPinStart, tab.id.uuidString)
  }
}
