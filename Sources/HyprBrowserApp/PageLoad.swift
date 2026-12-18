import Foundation

/// WebKit can leave the previous URL in place after a provisional load fails.
package struct PageLoad {
  private var address: String
  private var published: PageEvent?

  package init(address: String) { self.address = address }

  package mutating func begin(_ address: String) {
    self.address = address
    published = nil
  }

  package mutating func completed(address: String, title: String) -> PageEvent? {
    self.address = address
    let event = PageEvent.changed(address: address, title: String(title.prefix(1024)))
    guard event != published else { return nil }
    published = event
    return event
  }

  package func retryAddress(current: URL?, failed: Bool) -> String? {
    failed || current == nil ? address : nil
  }
}
