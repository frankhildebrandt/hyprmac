import Foundation

/// A prompt can change directories without printing anything or sending OSC 7.
@MainActor public final class BackgroundMonitor {
  private let session: WindowSession
  private let resolver: BackgroundResolver
  private let apply: @MainActor (BackgroundStyle) -> Void
  private var monitor: Task<Void, Never>?

  public init(
    settings: WindowSettings, session: WindowSession,
    apply: @escaping @MainActor (BackgroundStyle) -> Void
  ) {
    self.session = session
    self.resolver = BackgroundResolver(settings: settings)
    self.apply = apply
  }

  public func setVisible(_ visible: Bool) {
    guard visible else {
      monitor?.cancel()
      monitor = nil
      return
    }
    guard monitor == nil else { return }
    monitor = Task { [session, resolver, apply] in
      var previous: URL?
      var initial = true
      while !Task.isCancelled {
        let directory = await session.workingDirectory
        if initial || directory != previous {
          let style = await resolver.background(in: directory)
          if await session.workingDirectory == directory, !Task.isCancelled {
            apply(style)
            previous = directory
            initial = false
          }
        }
        try? await Task.sleep(for: .milliseconds(300), tolerance: .milliseconds(50))
      }
    }
  }

  deinit { monitor?.cancel() }
}

/// Never perform filesystem traversal on the PTY, UI or cooperative executor.
public actor BackgroundResolver {
  private nonisolated let queue = DispatchSerialQueue(label: "HyprTerm.projects", qos: .utility)
  public nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

  private let settings: WindowSettings
  private var choices: [[String]: WindowSettings.BackgroundShader] = [:]
  private var remaining: [WindowSettings.BackgroundShader] = []
  public init(settings: WindowSettings) { self.settings = settings }

  public func background(in directory: URL?) -> BackgroundStyle {
    settings.background(in: directory) { scope in
      if let choice = choices[scope] { return choice }
      if remaining.isEmpty {
        remaining = WindowSettings.BackgroundShader.allCases.filter(\.isEffect).shuffled()
      }
      let choice = remaining.removeLast()
      choices[scope] = choice
      return choice
    }
  }
}
