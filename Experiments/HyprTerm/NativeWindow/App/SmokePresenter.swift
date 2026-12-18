import Foundation
import Metal
import QuartzCore
import Synchronization
import TerminalWindow

/// One signal per drawable. Neither a different redraw nor GPU completion proves presentation.
private final class PresentSignal: Sendable {
  private let time = Mutex<CFTimeInterval>(0)
  private let ready = DispatchSemaphore(value: 0)

  func record(_ presented: CFTimeInterval) {
    time.withLock { $0 = presented }
    ready.signal()
  }

  func sample(start: CFTimeInterval, submitted: CFTimeInterval) throws -> Presentation {
    guard ready.wait(timeout: .now() + 2) == .success,
      let sample = Presentation(start: start, submitted: submitted, presented: time.withLock { $0 })
    else { throw WindowError.noPresentation }
    return sample
  }
}

struct SmokePresenter {
  let drawables: Drawables
  let probe: SmokeProbe

  /// Run only on the dedicated queue. Read the captured pixels after the present callback.
  func present(since start: CFTimeInterval) throws -> Presentation {
    let signal = PresentSignal()
    var submitted: CFTimeInterval = 0
    let frame = try autoreleasepool {
      let drawable = try drawables.next()
      drawable.addPresentedHandler { signal.record($0.presentedTime) }
      return try probe.draw(into: drawable.texture) { command in
        submitted = CACurrentMediaTime()
        command.present(drawable)
      }
    }
    let sample = try signal.sample(start: start, submitted: submitted)
    try probe.verify(frame)
    return sample
  }
}
