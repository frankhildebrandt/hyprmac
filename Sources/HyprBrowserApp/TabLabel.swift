import HyprBrowserKit
import SwiftUI

extension BrowserTab {
  var closeLabel: LocalizedStringKey { pin == nil ? "Tab schließen" : "Pin entladen" }

  var symbol: String {
    if !isWeb && pin == nil { return "bubble.left.and.text.bubble.right" }
    guard let pin else { return address == "about:blank" ? "square.dashed" : "globe" }
    let symbol = pin.scope == .window ? "pin.circle" : "pin"
    return pin.isUnloaded ? symbol : symbol + ".fill"
  }

  var label: String {
    let icon = pin?.icon.map { $0 + " " } ?? ""
    return icon + (pin?.name ?? pageLabel)
  }

  private var pageLabel: String {
    if case .t3(let target) = content { return "T3 · " + target.threadID }
    if !title.isEmpty { return title }
    if address == "about:blank" { return String(localized: "Neuer Tab") }
    return URL(string: address)?.host ?? address
  }
}
