import Foundation
import HyprBrowserControl
import HyprBrowserKit

package struct PinEntry {
  let tab: BrowserTab
  package var start: String
  package var name: String
  package var icon: String

  var problem: BrowserNotice? {
    guard let address = try? BrowserAddress.resolve(start), address != "about:blank" else {
      return { text in text("Enter a valid HTTP or HTTPS address.") }
    }
    guard tab.acceptsPinStart(address) else {
      return { text in text("Unload the pinned tab before switching to a different website.") }
    }
    guard (try? BrowserCommand.checkPinName(name)) != nil else {
      return { text in text("Remove leading or trailing spaces or shorten the name.") }
    }
    guard (try? BrowserCommand.checkPinIcon(icon)) != nil else {
      return { text in text("Use a single character or emoji as the icon.") }
    }
    return nil
  }
}

extension BrowserScene {
  package func editPin(_ item: BrowserTab) {
    guard closeRequest == nil, let tab = window.tab(ifVisible: item.id),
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
