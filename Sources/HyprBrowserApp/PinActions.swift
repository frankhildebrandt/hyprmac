import Foundation
import HyprBrowserKit

extension BrowserScene {
  package var pinNavigationHint: String? {
    guard let pin = selected?.pin,
      let name = profiles.first(where: { $0.id == pin.workspace })?.name
    else { return nil }
    return "Dieses Ziel liegt außerhalb des Pins. Öffne die Startseite als normalen Tab im Profil "
      + "„\(name)“, melde dich bei Bedarf dort an und lade den Pin neu."
  }

  package func openPinStart() {
    guard let tab = selected, tab.pin != nil else { return }
    perform(.openPinStart, tab.id.uuidString)
  }
}
