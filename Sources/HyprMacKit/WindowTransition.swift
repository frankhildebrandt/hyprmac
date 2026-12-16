import CoreGraphics

struct WindowTransition {
  let from: CGRect
  let to: CGRect

  /// Complete each system animation before changing the other AX attribute.
  var systemFrames: [CGRect] {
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
  let first: CGRect
  var retry: CGRect?
  var frame: CGRect { retry ?? first }

  var minimum: CGSize? {
    guard let retry, first.size == retry.size else { return nil }
    let size = CGSize(
      width: retry.width > target.width + 1 ? retry.width : 0,
      height: retry.height > target.height + 1 ? retry.height : 0)
    return size == .zero ? nil : size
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
