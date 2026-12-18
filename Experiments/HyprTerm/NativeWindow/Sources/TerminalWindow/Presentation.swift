/// All three timestamps must use the same monotonic host clock in seconds.
public struct Presentation: Sendable {
  public enum Failure: Error, Equatable {
    case noTimestamp
    case invalidOrder(start: Double, encoded: Double, presented: Double)
  }

  public let toEncodedMS: Double
  public let toPresentMS: Double

  public init(start: Double, encoded: Double, presented: Double) throws {
    guard presented != 0 else { throw Failure.noTimestamp }
    guard start > 0, encoded >= start, presented >= encoded, presented.isFinite
    else { throw Failure.invalidOrder(start: start, encoded: encoded, presented: presented) }
    toEncodedMS = (encoded - start) * 1000
    toPresentMS = (presented - start) * 1000
  }

  /// Rerender only the current drawable. Never repeat the PTY input that led to it.
  public static func measure(_ draw: () throws -> Presentation) throws -> Presentation? {
    for _ in 0..<2 {
      do { return try draw() } catch Failure.noTimestamp { continue }
    }
    return nil
  }
}
