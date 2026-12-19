import AppKit
import HyprIPC

@MainActor public final class WindowTiling: NSObject {
  private let session: UUID?
  private let center: NotificationCenter
  private let apply: (Set<Int>) -> Void
  private var query: Task<Void, Never>?
  private var changed = false

  package init(
    session: UUID?, center: NotificationCenter = DistributedNotificationCenter.default(),
    apply: @escaping (Set<Int>) -> Void
  ) {
    self.session = session
    self.center = center
    self.apply = apply
  }

  public convenience init(
    windowNumber: Int, session: UUID? = nil,
    center: NotificationCenter = DistributedNotificationCenter.default(),
    setTiled: @escaping (Bool) -> Void
  ) {
    self.init(session: session, center: center) { setTiled($0.contains(windowNumber)) }
  }

  public func start() {
    center.addObserver(
      self, selector: #selector(invalidated), name: Endpoint.tilingChanged(session: session),
      object: nil)
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(terminated), name: NSWorkspace.didTerminateApplicationNotification,
      object: nil)
    refresh()
  }

  public func stop() {
    center.removeObserver(self)
    NSWorkspace.shared.notificationCenter.removeObserver(self)
    query?.cancel()
    query = nil
  }

  @objc private func invalidated(_ event: Notification) { refresh() }

  @objc private func terminated(_ event: Notification) {
    let app = event.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
    if app?.bundleIdentifier == "de.frankhildebrandt.HyprMac" { refresh() }
  }

  /// Coalesce changes during a socket read and discard a reply that is already stale.
  public func refresh() {
    changed = true
    guard query == nil else { return }
    query = Task {
      repeat {
        changed = false
        let tiles = await Self.read(session: session)
        guard !Task.isCancelled else { return }
        if !changed { apply(tiles) }
      } while changed
      query = nil
    }
  }

  package static func read(session: UUID?) async -> Set<Int> {
    await Task.detached {
      let request = #"{"jsonrpc":"2.0","id":1,"method":"desktop.status"}"#
      guard let response = try? Endpoint.desktop.call(request, session: session),
        let status = try? Wire.decode(response)["result"] as? Message,
        status["enabled"] as? Bool == true, status["trusted"] as? Bool == true,
        let windows = status["windows"] as? [Message]
      else { return Set<Int>() }
      let pid = ProcessInfo.processInfo.processIdentifier
      return Set(
        windows.compactMap { window -> Int? in
          guard window["pid"] as? Int32 == pid, window["tiled"] as? Bool == true else { return nil }
          return window["number"] as? Int
        })
    }.value
  }
}
