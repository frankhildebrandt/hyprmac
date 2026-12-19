import Foundation
import QuartzCore
import TerminalWindow

/// Keep shader compilation and drawable waits off both AppKit and the PTY queue.
actor CloudRenderer {
  private nonisolated let queue = DispatchSerialQueue(
    label: "HyprTerm.clouds", qos: .utility, autoreleaseFrequency: .workItem)
  nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

  private let drawables: Drawables
  private var shader: HotPinkClouds?

  init(drawables: Drawables) {
    self.drawables = drawables
  }

  func draw(at time: Float, opacity: Double) throws {
    guard !Task.isCancelled, let drawable = try? drawables.next() else { return }
    let clouds = try shader ?? HotPinkClouds(device: drawable.texture.device)
    shader = clouds
    try Task.checkCancellation()
    let command = try clouds.encode(into: drawable.texture, at: time, opacity: opacity)
    command.present(drawable)
    command.commit()
  }
}
