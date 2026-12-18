import Foundation
import HyprBrowserControl
import HyprBrowserKit

package struct PinEntry {
  let tab: BrowserTab
  package var start: String
  package var name: String
  package var icon: String

  var problem: LocalizedStringResource? {
    guard let address = try? BrowserAddress.resolve(start), address != "about:blank" else {
      return "Gib eine gültige HTTP- oder HTTPS-Adresse ein."
    }
    guard tab.acceptsPinStart(address) else {
      return "Entlade den Pin zuerst, um zu einer anderen Website zu wechseln."
    }
    guard (try? BrowserCommand.checkPinName(name)) != nil else {
      return "Entferne Leerzeichen am Rand oder kürze den Namen."
    }
    guard (try? BrowserCommand.checkPinIcon(icon)) != nil else {
      return "Das Icon kann ein einzelnes Zeichen oder Emoji sein."
    }
    return nil
  }
}

extension BrowserScene {
  package func editPin(_ item: BrowserTab) {
    guard closeRequest == nil, let tab = window.tabs.first(where: { $0.id == item.id }),
      let pin = tab.pin
    else { return }
    location = nil
    nameEntry = nil
    editing = false
    pinEntry = PinEntry(tab: tab, start: pin.start, name: pin.name ?? "", icon: pin.icon ?? "")
  }

  package func submitPin() {
    guard let entry = pinEntry, entry.problem == nil else { return }
    perform(.configurePin, entry.tab.id.uuidString, entry.start, entry.name, entry.icon)
    pinEntry = nil
  }
}
