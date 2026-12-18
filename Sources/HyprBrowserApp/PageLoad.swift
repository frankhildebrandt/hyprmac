import Foundation
import HyprBrowserKit

/// WebKit can leave the previous URL in place after a provisional load fails.
package struct PageLoad {
  private enum Phase { case provisional, existingDocument, displayed }
  private var address: String
  private var document: URL?
  private var active: AnyObject?
  private var phase = Phase.provisional
  private var published: PageEvent?
  private var blockedStart: String?
  package var source: URL? { URL(string: address) }

  package init(address: String) { self.address = address }

  /// WebKit supplies the same WKNavigation to the delegate throughout a main-frame load.
  package mutating func started(_ navigation: AnyObject?) {
    active = navigation
    phase = .provisional
  }

  func isCurrent(_ navigation: AnyObject?) -> Bool {
    active != nil && active === navigation
  }

  mutating func finish(_ navigation: AnyObject?) -> Bool {
    guard isCurrent(navigation) else { return false }
    active = nil
    return true
  }

  package mutating func failure(_ error: any Error, for navigation: AnyObject?) -> String? {
    guard finish(navigation) else { return nil }
    if (error as? URLError)?.code == .cancelled {
      phase = .displayed
      return nil
    }
    return error.localizedDescription
  }

  package func canPin(_ expected: String, displayed: URL?) -> Bool {
    phase == .displayed && document?.absoluteString == expected
      && displayed?.absoluteString == expected
  }

  package func responsePolicy(_ url: URL?, in pin: BrowserPin) -> Navigation {
    guard phase != .displayed else { return .cancel }
    return Navigation.route(url, target: .main, pin: pin, source: source)
  }

  /// Only a blocked main-frame request should offer to open the pin's start page.
  @discardableResult
  package mutating func reject(
    _ policy: Navigation, target: Navigation.Target = .main, pinStart: String?
  ) -> Bool {
    guard target == .main, policy == .blocked || policy == .cancel else { return false }
    if phase != .displayed {
      active = nil
      phase = .displayed
    }
    guard policy == .blocked, let pinStart else { return false }
    blockedStart = pinStart
    return true
  }

  package mutating func begin(_ address: String, restoring: Bool = false) {
    blockedStart = nil
    if phase == .displayed, !restoring, address.contains("#"), document?.absoluteString == address {
      return
    }
    self.address = address
    phase = restoring || changesOnlyFragment(to: address) ? .existingDocument : .provisional
    published = nil
  }

  private func changesOnlyFragment(to address: String) -> Bool {
    guard let previous = document?.absoluteString, previous != address else { return false }
    return previous.prefix { $0 != "#" } == address.prefix { $0 != "#" }
  }

  package mutating func observed(address: String, title: String) -> PageEvent? {
    if phase == .existingDocument, address == self.address {
      return committed(address: address, title: title)
    }
    guard phase == .displayed, let document, let url = URL(string: address),
      document.scheme == url.scheme, document.host == url.host, document.port == url.port
    else { return nil }
    return publish(address: address, title: title)
  }

  package mutating func committed(address: String, title: String) -> PageEvent? {
    guard phase != .displayed else { return nil }
    phase = .displayed
    return publish(address: address, title: title)
  }

  private mutating func publish(address: String, title: String) -> PageEvent? {
    document = URL(string: address)
    self.address = address
    let event = PageEvent.changed(address: address, title: String(title.prefix(1024)))
    guard event != published else { return nil }
    published = event
    return event
  }

  package func retryAddress(current: URL?, failed: Bool, pinStart: String? = nil) -> String? {
    if let blockedStart {
      guard pinStart == nil, let document else { return pinStart ?? blockedStart }
      return failed || current != document ? document.absoluteString : nil
    }
    return failed || current == nil ? address : nil
  }
}
