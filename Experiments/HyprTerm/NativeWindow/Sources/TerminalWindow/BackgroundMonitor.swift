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
