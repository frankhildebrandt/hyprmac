import Foundation
import HyprBrowserControl
import HyprBrowserKit

package enum Navigation: Equatable {
  package enum Target { case main, subframe, newWindow }
  case allow
  case cancel
  case blocked
  case openTab(String)

  package static func route(
    _ url: URL?, target: Target, pin: BrowserPin? = nil, source: URL? = nil,
    isLink: Bool = false, method: String? = "GET"
  ) -> Self {
    guard let url else { return .cancel }
    guard let address = try? BrowserAddress.resolve(url.absoluteString) else { return .cancel }
    if target == .subframe { return .allow }
    if let pin {
      if target == .main, pin.allows(url, from: source) { return .allow }
      return isLink && method == "GET" ? .openTab(address) : .blocked
    }
    if target == .main { return .allow }
    return method == "GET" ? .openTab(address) : .cancel
  }
}
