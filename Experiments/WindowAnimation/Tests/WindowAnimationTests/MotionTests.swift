import CoreGraphics
import Testing

@testable import WindowAnimation

private let left = CGRect(x: 0, y: 80, width: 200, height: 240)
private let right = CGRect(x: 400, y: 0, width: 120, height: 400)

@Test func samplesPositionAndSizeAtElapsedTime() {
  let motion = Motion(from: left, to: right, start: 10, duration: 2)
  #expect(motion.frame(at: 11) == CGRect(x: 200, y: 40, width: 160, height: 320))
}

@Test func holdsEndpointsOutsideTheAnimationInterval() {
  let motion = Motion(from: left, to: right, start: 10, duration: 2)
  #expect(motion.frame(at: 9) == left)
  #expect(motion.frame(at: 14) == right)
}

@Test func easeUsesTimeOnTheHorizontalBezierAxis() {
  let motion = Motion(from: left, to: right, start: 0, duration: 1, curve: .ease)
  #expect(abs(motion.frame(at: 0.3125).minX - 215) < 0.001)
}

@Test func reversingMidFlightStartsAtTheCurrentFrame() {
  let motion = Motion(from: left, to: right, start: 5, duration: 1, curve: .ease)
  let reversed = motion.reversed(at: 5.4)
  #expect(reversed.frame(at: 5.4) == motion.frame(at: 5.4))
  #expect(reversed.frame(at: 6.4) == left)
}
