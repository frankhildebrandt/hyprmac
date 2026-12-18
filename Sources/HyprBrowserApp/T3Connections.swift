import Foundation
import HyprBrowserControl
import HyprBrowserKit
import HyprIPC
import HyprT3
import Observation

@MainActor @Observable final class T3Connections {
  private(set) var profiles: [UUID: T3Connection] = [:]

  func execute(
    _ command: BrowserCommand, _ args: [String], window: BrowserWindow,
    make: BrowserRuntime.MakeT3Client
  ) throws -> Message {
    guard let tab = window.tabs.first(where: { $0.id == window.selection }),
      case .t3(let id) = tab.content, (tab.pin?.workspace ?? window.workspace) == window.workspace
    else { throw CommandError("Select a T3 tab in its original profile") }
    let profile = window.workspace
    let current = profiles[profile]
    switch command {
    case .statusT3:
      let history = current?.views[tab.id]?.history
      var result: Message = [
        "connected": current?.capabilities != nil, "busy": current?.busy == true,
        "loaded": history != nil, "tab": tab.id.uuidString,
      ]
      result["canSend"] = current?.canSend(tab.id) == true
      result["delivery"] = current?.views[tab.id]?.delivery?.rawValue
      result["state"] = history?.thread.status
      result["error"] = current?.failure.map { String(describing: $0) }
      return result
    case .disconnectT3:
      profiles.removeValue(forKey: profile)?.disconnect()
    case .connectT3:
      guard current?.busy != true, current?.capabilities == nil,
        let url = URL(string: args[2], encodingInvalidCharacters: false)
      else { throw CommandError("Disconnect before changing the T3 endpoint") }
      let connection: T3Connection
      do { connection = try T3Connection(client: make(url, profile), endpoint: url) } catch {
        throw CommandError("Invalid or unavailable T3 endpoint")
      }
      profiles[profile] = connection
      connection.run { connection.capabilities = try await connection.client.connect() }
    default:
      guard let current, current.capabilities != nil, !current.busy else {
        throw CommandError("T3 is disconnected or busy")
      }
      let view = current.views[tab.id] ?? T3ViewState()
      current.views[tab.id] = view
      switch command {
      case .sendT3:
        guard current.canSend(tab.id), UUID(uuidString: args[2]) == tab.id,
          view.history?.thread.id == id
        else {
          throw CommandError("Refresh the selected T3 tab before sending")
        }
        view.delivery = .pending
        current.run {
          do {
            try await current.client.send(args[3], to: id)
            view.delivery = .sent
          } catch {
            view.delivery = .unknown
            throw error
          }
        }
      case .refreshT3:
        current.run {
          let history = try await current.client.read(id, before: nil)
          guard history.thread.id == id else { throw T3Error.invalidResponse }
          view.history = history
        }
      default: throw CommandError("Unsupported T3 action")
      }
    }
    return ["accepted": true]
  }

  func reconcile(_ session: BrowserSession) {
    guard !profiles.isEmpty else { return }
    let live = Set(session.windows.filter(\.isOpen).flatMap(\.retainedTabIDs))
    for profile in profiles.values {
      profile.views = profile.views.filter { live.contains($0.key) }
    }
  }

  func stop() {
    for profile in profiles.values { profile.disconnect() }
    profiles.removeAll()
  }
}

@MainActor @Observable final class T3ViewState {
  enum Delivery: String { case pending, sent, unknown }
  var delivery: Delivery?
  var history: T3History?
}

@MainActor @Observable final class T3Connection {
  let client: any T3Client
  let endpoint: URL
  var views: [UUID: T3ViewState] = [:]
  var capabilities: T3Capabilities?
  private(set) var failure: T3Error?
  private var task: Task<Void, Never>?
  var busy: Bool { task != nil }

  init(client: any T3Client, endpoint: URL) {
    self.client = client
    self.endpoint = endpoint
  }

  func canSend(_ tab: UUID) -> Bool {
    capabilities?.canSend == true && views[tab]?.history?.thread.readOnly == false
  }

  func run(_ operation: @escaping @MainActor () async throws -> Void) {
    failure = nil
    task = Task {
      defer { task = nil }
      do {
        try Task.checkCancellation()
        try await operation()
      } catch {
        failure = error as? T3Error ?? .unavailable
      }
    }
  }

  func disconnect() {
    task?.cancel()
    Task { await client.disconnect() }
  }
}
