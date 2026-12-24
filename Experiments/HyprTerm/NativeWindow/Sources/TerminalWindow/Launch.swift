import AppKit
import HyprIPC

public enum Launch: Sendable {
  case awaitWindow
  case interactive
  case smoke

  /// Register only as a process-local fallback. Explicit user preferences take precedence.
  public var inputDefaults: [String: Bool] {
    self == .smoke ? [:] : ["ApplePressAndHoldEnabled": false]
  }

  public init?(arguments: [String]) {
    switch arguments {
    case []: self = .interactive
    case TerminalWindowCommand.launchArguments: self = .awaitWindow
    case ["--smoke"]: self = .smoke
    default: return nil
    }
  }
}

extension Launch {
  package typealias Instance = (pid: pid_t, url: URL, started: Date)

  package func previous(_ current: Instance, running: [Instance]) -> pid_t? {
    guard self == .interactive else { return nil }
    let earlier = running.filter {
      $0.pid > 0 && $0.pid != current.pid && $0.url == current.url
        && ($0.started, $0.pid) < (current.started, current.pid)
    }
    return earlier.min { ($0.started, $0.pid) < ($1.started, $1.pid) }?.pid
  }

  /// A forced second launch, such as `open -n`, forwards one request and never owns a shell.
  @MainActor public func redirectIfRunning() -> Bool {
    let current = NSRunningApplication.current
    guard self == .interactive, let id = current.bundleIdentifier, let url = current.bundleURL,
      let started = current.launchDate
    else { return false }
    let running = NSRunningApplication.runningApplications(withBundleIdentifier: id)
    let instances: [Instance] = running.compactMap { app in
      guard !app.isTerminated, let url = app.bundleURL, let date = app.launchDate else {
        return nil
      }
      return (app.processIdentifier, url, date)
    }
    guard let pid = previous((getpid(), url, started), running: instances) else { return false }
    NSApp.setActivationPolicy(.accessory)
    Task {
      do {
        try await TerminalWindowCommand.new.send(to: pid)
        NSRunningApplication(processIdentifier: pid)?.activate()
      } catch { NSLog("Cannot forward HyprTerm window: %@", error.localizedDescription) }
      NSApp.terminate(nil)
    }
    return true
  }
}
