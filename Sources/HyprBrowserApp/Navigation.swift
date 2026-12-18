import Foundation
import HyprBrowserControl

package enum Navigation: Equatable {
  package enum Target { case main, subframe, newWindow }
  case allow
  case cancel
  case openTab(String)

  package static func route(_ url: URL?, target: Target) -> Self {
    guard let url else { return .cancel }
    guard let address = try? BrowserAddress.resolve(url.absoluteString) else { return .cancel }
    return target == .newWindow ? .openTab(address) : .allow
  }
}
