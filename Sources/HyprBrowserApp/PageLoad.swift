import Foundation
import HyprBrowserKit

/// WebKit can leave the previous URL in place after a provisional load fails.
package struct PageLoad {
  private var address: String
  private var provisional = true
  private var published: PageEvent?
  private var blockedStart: String?
  var pinBlocked: Bool { blockedStart != nil }
  package var source: URL? { URL(string: address) }

  package init(address: String) { self.address = address }

  package func canPin(_ expected: String, displayed: URL?) -> Bool {
    !provisional && address == expected && displayed?.absoluteString == expected
  }

  package func acceptsResponse(_ url: URL, in pin: BrowserPin) -> Bool {
    !pinBlocked && Navigation.route(url, target: .main, pin: pin, source: source) == .allow
  }

  package mutating func blockPinNavigation(start: String) {
    blockedStart = start
  }

  package mutating func begin(_ address: String) {
    self.address = address
    provisional = true
    published = nil
    blockedStart = nil
  }

  package mutating func observed(address: String, title: String) -> PageEvent? {
    guard !provisional else { return nil }
    return completed(address: address, title: title)
  }

  package mutating func completed(address: String, title: String) -> PageEvent? {
    guard !pinBlocked else { return nil }
    provisional = false
    self.address = address
    let event = PageEvent.changed(address: address, title: String(title.prefix(1024)))
    guard event != published else { return nil }
    published = event
    return event
  }

  package func retryAddress(current: URL?, failed: Bool, pinStart: String? = nil) -> String? {
    if let blockedStart { return pinStart ?? blockedStart }
    return failed || current == nil ? address : nil
  }
}
