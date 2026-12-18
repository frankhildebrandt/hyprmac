import Foundation
import HyprBrowserKit

package enum PageEvent: Equatable, Sendable {
  case open(String)
  case changed(address: String, title: String)
}

extension BrowserController {
  package func receive(_ event: PageEvent, from request: PageRequest) throws {
    guard let window = try? session.window(request.window), window.isOpen else { return }
    switch event {
    case .changed(let address, let title):
      try recordPage(request.tab, in: request.window, address: address, title: title)
    case .open(let address):
      guard window.workspace == request.workspace, window.selection == request.tab else { return }
      try execute(["browser.tab.open", window.id.uuidString, address])
    }
  }
}
