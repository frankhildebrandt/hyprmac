import QuartzCore
import os

@MainActor public final class BackgroundAnimation {
  private let start = CACurrentMediaTime()
  private let draw: @MainActor (Float) async throws -> Void
  private var frames: Task<Void, Never>?

  public init(draw: @escaping @MainActor (Float) async throws -> Void) {
    self.draw = draw
  }

  public func update(visible: Bool, reduceMotion: Bool) {
    frames?.cancel()
    guard visible else { return }
    frames = Task { [start, draw] in
      do {
        while !Task.isCancelled {
          try await draw(reduceMotion ? 0 : Float(CACurrentMediaTime() - start))
          if reduceMotion { return }
          try await Task.sleep(for: .milliseconds(67), tolerance: .milliseconds(5))
        }
      } catch is CancellationError {
      } catch {
        Logger().error("Background animation stopped: \(error.localizedDescription)")
      }
    }
  }

  deinit { frames?.cancel() }
}
