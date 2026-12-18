/// All three timestamps must use the same monotonic host clock in seconds.
public struct Presentation: Sendable {
  public let toSubmitMS: Double
  public let toPresentMS: Double

  public init?(start: Double, submitted: Double, presented: Double) {
    guard start > 0, submitted >= start, presented >= submitted, presented.isFinite
    else { return nil }
    toSubmitMS = (submitted - start) * 1000
    toPresentMS = (presented - start) * 1000
  }
}
