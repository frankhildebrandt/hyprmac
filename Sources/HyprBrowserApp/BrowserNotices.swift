import Foundation
import HyprBrowserControl
import HyprBrowserKit

extension BrowserScene {
  /// Keep the English key until rendering so visible notices follow language changes.
  package static func message(for error: any Error, command: BrowserCommand?) -> String {
    switch command {
    case .pin where error is PinPageNotReady:
      "Wait for the page to load, then pin the tab again."
    case .pin: "Could not pin the tab."
    case .unpin: "Could not unpin the tab."
    case .configurePin: "Could not save changes to the pinned tab."
    case .openPinStart: "Could not open the pinned tab’s start page."
    case .connectT3:
      "Check the T3 endpoint and disconnect any existing session first."
    case .openT3:
      "Could not open the T3 link. Check the environment and thread ID."
    case .chooseT3, .threadsT3, .projectsT3, .catalogT3:
      "Selection unavailable. Reload the projects."
    case .sendT3, .launchT3:
      "Check the destination, message and write access. The request was not started."
    case .lookupT3, .reviewedT3, .receiptT3, .statusT3, .refreshT3, .earlierT3, .originT3,
      .disconnectT3:
      "Check the connection and select the T3 tab in its original profile."
    default: error.localizedDescription
    }
  }
}
