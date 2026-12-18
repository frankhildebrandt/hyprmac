import Foundation
import HyprBrowserControl
import HyprBrowserKit

extension BrowserScene {
  package static func message(for error: any Error, command: BrowserCommand?) -> String {
    switch command {
    case .pin where error is PinPageNotReady:
      String(localized: "Warte, bis die Seite geladen ist, und hefte den Tab dann erneut an.")
    case .pin: String(localized: "Der Tab konnte nicht angeheftet werden.")
    case .unpin: String(localized: "Der Pin konnte nicht losgelöst werden.")
    case .configurePin: String(localized: "Die Änderungen am Pin konnten nicht gespeichert werden.")
    case .openPinStart: String(localized: "Die Startseite des Pins konnte nicht geöffnet werden.")
    default: error.localizedDescription
    }
  }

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
