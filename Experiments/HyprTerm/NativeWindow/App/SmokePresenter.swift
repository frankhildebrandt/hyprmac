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

  func sample(start: CFTimeInterval, encoded: CFTimeInterval) throws -> Presentation {
    guard ready.wait(timeout: .now() + 2) == .success else { throw WindowError.noPresentation }
    return try Presentation(start: start, encoded: encoded, presented: time.withLock { $0 })
  }
}

struct SmokePresenter {
  let drawables: Drawables
  let probe: SmokeProbe

  func present(since start: CFTimeInterval) throws -> Presentation? {
    try Presentation.measure { try draw(since: start) }
  }

  private func draw(since start: CFTimeInterval) throws -> Presentation {
    let signal = PresentSignal()
    var encoded: CFTimeInterval = 0
    let frame = try autoreleasepool {
      let drawable = try drawables.next()
      drawable.addPresentedHandler { signal.record($0.presentedTime) }
      return try probe.draw(into: drawable.texture) { command in
        encoded = CACurrentMediaTime()
        command.present(drawable)
      }
    }
    let sample = Result { try signal.sample(start: start, encoded: encoded) }
    try probe.verify(frame)
    trace("pixels=ok size=\(probe.grid.width)x\(probe.grid.height) presentation=\(sample)")
    return try sample.get()
  }
}

func trace(_ message: String) {
  FileHandle.standardError.write(Data("HyprTerm smoke \(message)\n".utf8))
}
