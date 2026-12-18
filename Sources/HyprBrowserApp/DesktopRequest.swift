import Foundation
import HyprBrowserControl
import HyprBrowserKit
import HyprIPC
import HyprT3
import Synchronization

struct DesktopRequest: Equatable, Sendable {
  let navigation: UUID?
  let window: UUID
  let profile: UUID
  let selection: UUID?
  let address: String?
  let pin: BrowserPin?

  init(_ target: BrowserWindow, navigation: UUID?) {
    self.navigation = navigation
    window = target.id
    profile = target.workspace
    selection = target.selection
    address = target.selectedTab?.address
    pin = target.selectedTab?.pin
  }

  func matches(_ session: BrowserSession) -> Bool {
    guard let target = try? session.window(window), target.isOpen else { return false }
    return self == DesktopRequest(target, navigation: navigation)
  }
}

struct SupersededDesktopRequest: LocalizedError {
  var errorDescription: String? { "T3 target changed during discovery" }
}

extension BrowserRuntime {
  package typealias DiscoverT3 = @Sendable () async -> T3Desktop?

  @discardableResult
  package func perform(_ args: [String]) async throws -> Message {
    guard Self.needsDesktop(args) else { return try execute(args) }
    _ = try BrowserCommand.parse(args)
    let request = try begin(args)
    let desktop = await connections.discover()
    return try complete(args, request: request, desktop: desktop)
  }

  func begin(_ args: [String]) throws -> DesktopRequest {
    guard let controller else { throw CommandError("Browser is not ready") }
    let id = try controller.resolve(args[1], current: current())
    let opening = args[0] != BrowserCommand.searchT3.rawValue
    let request = try DesktopRequest(
      controller.session.window(id), navigation: opening ? UUID() : nil)
    if opening { connections.pendingNavigation[id] = request }
    return request
  }

  func complete(_ args: [String], request: DesktopRequest?, desktop: T3Desktop?) throws -> Message {
    if let request {
      if request.navigation != nil {
        guard connections.pendingNavigation[request.window] == request else {
          throw SupersededDesktopRequest()
        }
        connections.pendingNavigation[request.window] = nil
      }
      guard let controller, request.matches(controller.session),
        (try? controller.resolve(args[1], current: current())) == request.window
      else { throw SupersededDesktopRequest() }
    }
    return try execute(args, desktop: desktop)
  }

  nonisolated static func needsDesktop(_ args: [String]) -> Bool {
    switch args.first.flatMap(BrowserCommand.init(rawValue:)) {
    case .openWebT3, .searchT3: return true
    case .connectT3: return args.last.map(T3Desktop.isLocalEndpoint) == true
    case .openLocation:
      let input = args.last?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      return SearchEngine.localThreadInput(input) != nil
        || (input.hasPrefix("https://") && T3WebThread(link: input) != nil)
    default: return false
    }
  }

  /// Only the dedicated client queue waits for discovery. The main actor stays available.
  nonisolated static func waitForDesktop(_ discover: @escaping DiscoverT3) -> T3Desktop? {
    dispatchPrecondition(condition: .notOnQueue(.main))
    let result = Mutex<T3Desktop?>(nil)
    let ready = DispatchSemaphore(value: 0)
    let task = Task {
      let desktop = await discover()
      result.withLock { $0 = desktop }
      ready.signal()
    }
    guard ready.wait(timeout: .now() + 2) == .success else {
      task.cancel()
      return nil
    }
    return result.withLock { $0 }
  }
}
