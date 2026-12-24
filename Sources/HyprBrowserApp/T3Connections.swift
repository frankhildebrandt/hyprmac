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
    let current = byProfile[window.workspace]
    switch command {
    case .disconnectT3:
      byProfile.removeValue(forKey: window.workspace)?.disconnect()
      return ["accepted": true]
    case .searchT3: return search(args[2], on: desktop, with: current)
    case .connectT3:
      try connect(to: args[2], in: window, desktop: desktop, make: make)
      return ["accepted": true]
    default:
      guard let tab = window.selectedTab, case .t3(let id) = tab.content else {
        if command == .statusT3 { return connectionStatus(current) }
        throw CommandError("Select a T3 tab in its original profile")
      }
      return try perform(command, args, on: id, in: tab, with: current, open: open)
    }
  }

  private func search(_ query: String, on desktop: T3Desktop?, with current: T3Connection?)
    -> Message
  {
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
    return current.search.response(query)
  }

  /// Resume an interrupted session, or create the only connection of a profile.
  private func connect(
    to address: String, in window: BrowserWindow, desktop: T3Desktop?,
    make: BrowserRuntime.MakeT3Client
  ) throws {
    guard window.selectedTab?.content != .protectedT3 else {
      throw CommandError("Switch to the original T3 profile")
    }
    let current = byProfile[window.workspace]
    guard current?.busy != true, current?.capabilities == nil,
      let url = URL(string: address, encodingInvalidCharacters: false),
      current == nil || current?.endpoint == url
    else { throw CommandError("Disconnect before changing the T3 endpoint") }
    if let current, current.canResume {
      guard current.desktop == nil || current.desktop == desktop else {
        throw CommandError("Disconnect before changing the T3 desktop")
      }
      return current.connect()
    }
    let connection: T3Connection
    do {
      connection = try T3Connection(client: make(url), endpoint: url, desktop: desktop)
    } catch {
      throw CommandError("Invalid or unavailable T3 endpoint")
    }
    byProfile[window.workspace] = connection
    connection.connect()
  }

  /// Run an action of the selected T3 tab. Everything except receipts and status needs an idle
  /// connection to the tab's own endpoint.
  private func perform(
    _ command: BrowserCommand, _ args: [String], on id: T3ThreadID, in tab: BrowserTab,
    with current: T3Connection?, open: (T3ThreadID, URL) throws -> Message
  ) throws -> Message {
    if command == .receiptT3 { return try receipt(args[2], of: current) }
    if command == .statusT3 { return status(of: tab.id, on: current) }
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
    case .projectsT3: try current.catalog.loadProjects(next: args[2] == "next", on: current)
    case .threadsT3:
      try current.catalog.loadThreads(of: args[2], next: args[3] == "next", on: current)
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
    return ["accepted": true]
  }

  private func receipt(_ id: String, of connection: T3Connection?) throws -> Message {
    guard let request = connection?.receipt, request.id == UUID(uuidString: id) else {
      throw CommandError("Unknown T3 request")
    }
    var result: Message = ["state": request.state.rawValue, "requestID": request.id.uuidString]
    result["lookup"] = request.lookup?.rawValue
    result["operation"] = request.operation
    return result
  }

  private func status(of tab: UUID, on current: T3Connection?) -> Message {
    let history = current?.views[tab]?.history
    var result = connectionStatus(current)
    result["loaded"] = history != nil
    result["tab"] = tab.uuidString
    result["requestID"] = current?.receipt?.id.uuidString
    result["canLaunch"] = current?.outstanding == nil && current?.capabilities?.canLaunch == true
    result["canSend"] = current?.canSend(tab) == true
    result["delivery"] = current?.views[tab]?.delivery?.rawValue
    result["messageCount"] = history?.messages.count
    result["hasEarlier"] = history?.earlierPosition != nil
    result["state"] = history?.thread.status
    result["error"] = current?.failure.map { String(describing: $0) }
    return result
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
