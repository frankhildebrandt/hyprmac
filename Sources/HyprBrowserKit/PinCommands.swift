import Foundation
import HyprBrowserControl
import HyprIPC

package struct PinPageNotReady: LocalizedError {
  package var errorDescription: String? { "Wait for the page to load before pinning this tab" }
}

extension BrowserController {
  func pinCommand(_ command: BrowserCommand, _ args: [String], in id: UUID) throws -> BrowserResult
  {
    let window = try session.window(id)
    let tab = try window.tabID(args[2])
    switch command {
    case .pin:
      guard let scope = PinScope(rawValue: args[3]) else { throw CommandError("Invalid pin scope") }
      let current = try window.visibleTab(tab)
      guard current.pin != nil || canPin(current) else { throw PinPageNotReady() }
      try store.update { try $0.pin(tab, in: id, scope: scope) }
    case .unpin:
      try store.update { try $0.unpin(tab, in: id) }
    case .configurePin:
      let current = try window.visibleTab(tab)
      guard var pin = current.pin else { throw CommandError("Expected a pin") }
      pin.start = try BrowserAddress.resolve(args[3])
      guard current.acceptsPinStart(pin.start) else {
        throw CommandError("Unload the pin before changing its site")
      }
      pin.name = args[4].isEmpty ? nil : args[4]
      pin.icon = args[5].isEmpty ? nil : args[5]
      try store.update { session in
        let index = try session.index(of: id)
        try session.windows[index].setPin(pin, on: current)
      }
    case .openPinStart:
      guard let pin = try window.visibleTab(tab).pin else { throw CommandError("Expected a pin") }
      return try openTab(pin.start, in: id, workspace: pin.workspace)
    default: throw CommandError("Invalid pin action")
    }
    return BrowserResult(["tab": tab.uuidString])
  }
}
