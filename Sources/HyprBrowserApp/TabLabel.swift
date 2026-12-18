import HyprBrowserKit
import HyprConfig
import SwiftUI

extension BrowserTab {
  func closeLabel(_ text: AppText) -> String { pin == nil ? text("Close Tab") : text("Unload Pin") }

  var symbol: String {
    if !isWeb && pin == nil { return "bubble.left.and.text.bubble.right" }
    guard let pin else { return address == "about:blank" ? "square.dashed" : "globe" }
    let symbol = pin.scope == .window ? "pin.circle" : "pin"
    return pin.isUnloaded ? symbol : symbol + ".fill"
  }

  func label(_ text: AppText) -> String {
    let icon = pin?.icon.map { $0 + " " } ?? ""
    return icon + (pin?.name ?? pageLabel(text))
  }

  private func pageLabel(_ text: AppText) -> String {
    if case .t3(let target) = content { return "T3 · " + target.threadID }
    if !title.isEmpty { return title }
    if address == "about:blank" { return text("New Tab") }
    return URL(string: address)?.host ?? address
  }
}
