import HyprBrowserKit
import SwiftUI

extension BrowserTab {
  var closeLabel: LocalizedStringKey { pin == nil ? "Tab schließen" : "Pin entladen" }

  var symbol: String {
    guard let pin else { return address == "about:blank" ? "square.dashed" : "globe" }
    let symbol = pin.scope == .window ? "pin.circle" : "pin"
    return pin.isUnloaded ? symbol : symbol + ".fill"
  }

  var label: String {
    let icon = pin?.icon.map { $0 + " " } ?? ""
    return icon + (pin?.name ?? pageLabel)
  }

  private var pageLabel: String {
    if !title.isEmpty { return title }
    if address == "about:blank" { return String(localized: "Neuer Tab") }
    return URL(string: address)?.host ?? address
  }
}
