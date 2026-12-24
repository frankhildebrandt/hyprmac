import CoreGraphics
import Testing

@testable import WindowAnimation

private let goal = CGRect(x: 100, y: 260, width: 400, height: 200)

@Test func frameErrorIsTheLargestDeviationInPositionOrSize() {
  #expect(goal.frameError(to: goal) == 0)
  #expect(goal.offsetBy(dx: -0.5, dy: 3).frameError(to: goal) == 3)
  #expect(goal.insetBy(dx: 5, dy: 0).frameError(to: goal) == 10)
}
