import Foundation
import HyprIPC
import HyprT3

extension BrowserController {
  /// Commit the window and its first tab together before asking AppKit to show them.
  func openExternalLink(
    _ input: String, target: String, current: UUID?, desktop: T3Desktop?
  ) throws -> BrowserResult {
    let address: String
    if SearchEngine.isThreadInput(input) {
      guard let desktop else { throw T3DesktopUnavailable() }
      guard let local = T3WebThread(link: input)?.address(on: desktop) else {
        throw CommandError("Invalid thread for the local T3 environment")
      }
      address = local
    } else {
      address = input
    }
    guard let target = BrowserLinkTarget(rawValue: target) else {
      throw CommandError("Invalid browser link target")
    }
    return try store.update { session in
      let window: UUID
      switch target {
      case .newWindow: window = session.newWindow()
      case .newTab:
        if let current, session.windows.contains(where: { $0.id == current && $0.isOpen }) {
          window = current
        } else {
          window = session.newWindow()
        }
      case .named(let name): window = try session.activate(name, settings: settings)
      }
      let tab = try session.open(address, in: window)
      return BrowserResult(
        ["window": window.uuidString, "tab": tab.uuidString], effect: .focus(window))
    }
  }
}
