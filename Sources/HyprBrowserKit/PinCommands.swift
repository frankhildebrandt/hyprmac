import Foundation
import HyprBrowserControl
import HyprIPC

extension BrowserController {
  func pinCommand(_ command: BrowserCommand, _ args: [String], in id: UUID) throws -> BrowserResult
  {
    let window = try session.window(id)
    let tab = try window.tabID(args[2])
    switch command {
    case .pin:
      guard let scope = PinScope(rawValue: args[3]) else { throw CommandError("Invalid pin scope") }
      try store.update { try $0.pin(tab, in: id, scope: scope) }
    case .unpin:
      try store.update { try $0.unpin(tab, in: id) }
    case .openPinStart:
      guard let pin = try window.visibleTab(tab).pin else { throw CommandError("Expected a pin") }
      return try openTab(pin.start, in: id, workspace: pin.workspace)
    default: throw CommandError("Invalid pin action")
    }
    return BrowserResult(["tab": tab.uuidString])
  }
}
