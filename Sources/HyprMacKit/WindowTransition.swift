import CoreGraphics

struct WindowTransition {
  let from: CGRect
  let to: CGRect

  /// An app busy with another window's Dock animation may briefly stop answering AX.
  static func read(to target: CGRect, frame: () -> CGRect?) async -> WindowTransition? {
    for attempt in 0..<3 {
      if attempt > 0 { try? await Task.sleep(for: .milliseconds(80)) }
      guard !Task.isCancelled else { return nil }
      if let from = frame() { return WindowTransition(from: from, to: target) }
    }
    return nil
  }

  /// Shrink before moving and expand at the destination so macOS need not clip the window.
  func steps(system: Bool, duration: Int) -> [CGRect]? {
    guard system || duration == 0 else { return nil }
    let small = CGSize(width: min(from.width, to.width), height: min(from.height, to.height))
    var steps: [CGRect] = []
    if from.size != small { steps.append(CGRect(origin: from.origin, size: small)) }
    if from.origin != to.origin { steps.append(CGRect(origin: to.origin, size: small)) }
    if small != to.size { steps.append(to) }
    return steps
  }
}

struct Placement {
  let target: CGRect
  private(set) var frame: CGRect?
  private(set) var minimum: CGSize?
  private var previous: CGSize?
  private var readings = 0

  init(target: CGRect) {
    self.target = target
  }

  var needsRetry: Bool {
    readings < 3 && frame?.matches(target) != true && minimum == nil
  }

  mutating func observe(_ actual: CGRect?, resized: Bool) {
    readings += 1
    frame = actual
    defer { previous = resized ? actual?.size : nil }
    guard resized, let size = actual?.size, size == previous else { return }
    let limit = CGSize(
      width: size.width > target.width + 1 ? size.width : 0,
      height: size.height > target.height + 1 ? size.height : 0)
    if limit != .zero { minimum = limit }
  }

  /// Learn each dimension once until a refresh, even if a layout is infeasible.
  func newMinimum(after previous: CGSize) -> CGSize? {
    guard let minimum else { return nil }
    let updated = CGSize(
      width: previous.width > 0 ? previous.width : minimum.width,
      height: previous.height > 0 ? previous.height : minimum.height)
    return updated == previous ? nil : updated
  }
}
