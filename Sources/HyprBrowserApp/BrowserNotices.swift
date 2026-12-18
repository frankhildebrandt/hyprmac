import Foundation
import HyprBrowserControl
import HyprBrowserKit
import HyprConfig

/// Resolve messages at display time, leaving diagnostic details verbatim.
typealias BrowserNotice = (AppText) -> String

extension BrowserScene {
  package nonisolated static func message(
    for error: any Error, command: BrowserCommand?, text: AppText = AppText()
  ) -> String {
    if error is T3DesktopUnavailable { return text("Start T3 Code on this Mac and try again.") }
    if error is InvalidLocalT3Link || command == .openT3 || command == .openWebT3 {
      return text("Could not open the T3 link. Check the environment and thread ID.")
    }
    return switch command {
    case .pin where error is PinPageNotReady:
      text("Wait for the page to load, then pin the tab again.")
    case .pin: text("Could not pin the tab.")
    case .unpin: text("Could not unpin the tab.")
    case .configurePin: text("Could not save changes to the pinned tab.")
    case .openPinStart: text("Could not open the pinned tab’s start page.")
    case .connectT3:
      text("Check the T3 endpoint and disconnect any existing session first.")
    case .searchT3, .chooseT3, .threadsT3, .projectsT3, .catalogT3:
      text("Selection unavailable. Reload the projects.")
    case .sendT3, .launchT3:
      text("Check the destination, message and write access. The request was not started.")
    case .lookupT3, .reviewedT3, .receiptT3, .statusT3, .refreshT3, .earlierT3, .originT3,
      .disconnectT3:
      text("Check the connection and select the T3 tab in its original profile.")
    case .reloadConfig: text("Could not reload configuration · %@", error.localizedDescription)
    default: text("Operation failed · %@", error.localizedDescription)
    }
  }
}
