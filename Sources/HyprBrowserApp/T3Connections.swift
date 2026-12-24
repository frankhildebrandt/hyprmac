import Foundation
import HyprBrowserControl
import HyprBrowserKit
import HyprIPC
import HyprT3
import Observation

@MainActor @Observable final class T3Connections {
  let discover: BrowserRuntime.DiscoverT3
  @ObservationIgnored var pendingNavigation: [UUID: DesktopRequest] = [:]
  private(set) var byProfile: [UUID: T3Connection] = [:]

  init(discover: @escaping BrowserRuntime.DiscoverT3) { self.discover = discover }

  func execute(
    _ command: BrowserCommand, _ args: [String], window: BrowserWindow, desktop: T3Desktop?,
    make: BrowserRuntime.MakeT3Client, open: (T3ThreadID, URL) throws -> Message
  ) throws -> Message {
    let profile = window.workspace
    if command == .disconnectT3 {
      byProfile.removeValue(forKey: profile)?.disconnect()
      return ["accepted": true]
    }
    let current = byProfile[profile]
    if command == .searchT3 {
      guard let desktop else {
        return ["state": "offline", "reason": "desktopUnavailable", "threads": [Message]()]
      }
      guard let current, current.matches(desktop), current.capabilities != nil else {
        return [
          "state": "offline", "threads": [Message](), "endpoint": desktop.endpoint.absoluteString,
          "reason": current?.matches(desktop) == false ? "differentEndpoint" : "signInRequired",
        ]
      }
      current.refreshSearch(on: desktop)
      return current.search.response(args[2])
    }
    if command == .connectT3 {
      guard window.selectedTab?.content != .protectedT3 else {
        throw CommandError("Switch to the original T3 profile")
      }
      guard current?.busy != true, current?.capabilities == nil,
        let url = URL(string: args[2], encodingInvalidCharacters: false),
        current == nil || current?.endpoint == url
      else { throw CommandError("Disconnect before changing the T3 endpoint") }
      if let current, current.canResume {
        guard current.desktop == nil || current.desktop == desktop else {
          throw CommandError("Disconnect before changing the T3 desktop")
        }
        current.connect()
      } else {
        let connection: T3Connection
        do {
          connection = try T3Connection(client: make(url), endpoint: url, desktop: desktop)
        } catch {
          throw CommandError("Invalid or unavailable T3 endpoint")
        }
        byProfile[profile] = connection
        connection.connect()
      }
      return ["accepted": true]
    }
    guard let tab = window.selectedTab, case .t3(let id) = tab.content else {
      if command == .statusT3 { return connectionStatus(current) }
      throw CommandError("Select a T3 tab in its original profile")
    }
    switch command {
    case .receiptT3:
      guard let request = current?.receipt, request.id == UUID(uuidString: args[2]) else {
        throw CommandError("Unknown T3 request")
      }
      var result: Message = ["state": request.state.rawValue, "requestID": request.id.uuidString]
      result["lookup"] = request.lookup?.rawValue
      result["operation"] = request.operation
      return result
    case .statusT3:
      let history = current?.views[tab.id]?.history
      var result = connectionStatus(current)
      result["loaded"] = history != nil
      result["tab"] = tab.id.uuidString
      result["requestID"] = current?.receipt?.id.uuidString
      result["canLaunch"] = current?.outstanding == nil && current?.capabilities?.canLaunch == true
      result["canSend"] = current?.canSend(tab.id) == true
      result["delivery"] = current?.views[tab.id]?.delivery?.rawValue
      result["messageCount"] = history?.messages.count
      result["hasEarlier"] = history?.earlierPosition != nil
      result["state"] = history?.thread.status
      result["error"] = current?.failure.map { String(describing: $0) }
      return result
    default:
      guard let current, current.capabilities != nil, !current.busy else {
        throw CommandError("T3 is disconnected or busy")
      }
      guard tab.endpoint == nil || tab.endpoint == current.endpoint else {
        throw CommandError("Reconnect to the original T3 endpoint")
      }
      let view = current.views[tab.id] ?? T3ViewState()
      current.views[tab.id] = view
      switch command {
      case .lookupT3: try current.lookup(args[2])
      case .reviewedT3: try current.reviewed(args[2])
      case .catalogT3: return current.catalog.listing
      case .launchT3:
        guard current.capabilities?.canLaunch == true,
          let entry = current.catalog.projects.first(where: { $0.key == args[2] })
        else { throw CommandError("Unknown T3 project or missing launch permission") }
        return try current.write(args[3], to: .project(entry.item.id))
      case .projectsT3, .threadsT3:
        try current.catalog.load(command, args: args, on: current)
      case .chooseT3:
        if let launched = current.catalog.launched, launched.key == args[3] {
          return try open(launched.item, current.endpoint)
        }
        guard let entry = current.catalog.threads.first(where: { $0.key == args[3] })
        else { throw CommandError("Unknown T3 thread key") }
        return try open(entry.item.id, current.endpoint)
      case .sendT3:
        guard current.canSend(tab.id), UUID(uuidString: args[2]) == tab.id else {
          throw CommandError("Refresh the selected T3 tab before sending")
        }
        return try current.write(args[3], to: .thread(id, tab.id))
      case .refreshT3, .earlierT3:
        try current.read(id, in: view, earlier: command == .earlierT3)
      default: throw CommandError("Unsupported T3 action")
      }
    }
    return ["accepted": true]
  }

  private func connectionStatus(_ connection: T3Connection?) -> Message {
    [
      "connected": connection?.capabilities != nil, "busy": connection?.busy == true,
      "canResume": connection?.canResume == true,
    ]
  }

  func discardStaleNavigation(in session: BrowserSession) {
    pendingNavigation = pendingNavigation.filter { $0.value.matches(session) }
  }

  func reconcile(_ session: BrowserSession) {
    guard !byProfile.isEmpty else { return }
    let live = Set(session.windows.filter(\.isOpen).flatMap(\.retainedTabIDs))
    for connection in byProfile.values {
      connection.views = connection.views.filter { live.contains($0.key) }
    }
  }

  func stop() {
    for connection in byProfile.values { connection.disconnect() }
    byProfile.removeAll()
  }
}
