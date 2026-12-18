import Foundation

/// WebKit can leave the previous URL in place after a provisional load fails.
package struct PageLoad {
  private var address: String
  private var published: PageEvent?
  private(set) var pinBlocked = false
  var source: URL? { URL(string: address) }

  package init(address: String) { self.address = address }

  package mutating func blockPinNavigation(start: String) {
    address = start
    pinBlocked = true
  }

  package mutating func begin(_ address: String) {
    self.address = address
    published = nil
    pinBlocked = false
  }

  package mutating func completed(address: String, title: String) -> PageEvent? {
    guard !pinBlocked else { return nil }
    self.address = address
    let event = PageEvent.changed(address: address, title: String(title.prefix(1024)))
    guard event != published else { return nil }
    published = event
    return event
  }

  package func retryAddress(current: URL?, failed: Bool) -> String? {
    pinBlocked || failed || current == nil ? address : nil
  }
}
