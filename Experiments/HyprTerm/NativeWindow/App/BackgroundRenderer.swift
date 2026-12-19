import Foundation
import QuartzCore
import TerminalWindow

/// Keep shader compilation and drawable waits off both AppKit and the PTY queue.
actor BackgroundRenderer {
  private nonisolated let queue = DispatchSerialQueue(
    label: "HyprTerm.background", qos: .utility, autoreleaseFrequency: .workItem)
  nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

  private var shader: BackgroundPipeline?

  func draw(_ drawables: Drawables, at time: Float, style: ShaderStyle) throws {
    guard !Task.isCancelled, let drawable = try? drawables.next() else { return }
    let pipeline = try shader ?? BackgroundPipeline(device: drawable.texture.device)
    shader = pipeline
    try Task.checkCancellation()
    let command = try pipeline.encode(into: drawable.texture, at: time, style: style)
    try Task.checkCancellation()
    command.present(drawable)
    command.commit()
  }
}
