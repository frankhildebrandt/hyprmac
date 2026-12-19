import TerminalWindow
import Testing

@MainActor struct BackgroundAnimationTests {
  @Test(.timeLimit(.minutes(1)))
  func reduceMotionKeepsOneStillFrameEvenAfterAResize() async throws {
    let (ticks, output) = AsyncStream<Float>.makeStream()
    let animation = BackgroundAnimation { time in output.yield(time) }
    var frames = ticks.makeAsyncIterator()
    for _ in 0..<2 {
      animation.update(visible: true, reduceMotion: true)
      #expect(await frames.next() == 0)
    }
    try await Task.sleep(for: .milliseconds(200))
    output.finish()
    #expect(await frames.next() == nil)
  }

  @Test(.timeLimit(.minutes(1)))
  func aVisibleBackdropAdvancesTime() async throws {
    let (ticks, output) = AsyncStream<Float>.makeStream()
    let animation = BackgroundAnimation { time in output.yield(time) }
    var frames = ticks.makeAsyncIterator()
    animation.update(visible: true, reduceMotion: false)
    let first = try #require(await frames.next())
    let second = try #require(await frames.next())
    animation.update(visible: false, reduceMotion: false)
    #expect(second > first)
  }

  @Test(.timeLimit(.minutes(1)))
  func aHiddenBackdropStopsSchedulingFrames() async throws {
    let (ticks, output) = AsyncStream<Float>.makeStream()
    let animation = BackgroundAnimation { time in output.yield(time) }
    animation.update(visible: true, reduceMotion: false)
    var frames = ticks.makeAsyncIterator()
    let first = try #require(await frames.next())
    animation.update(visible: false, reduceMotion: false)
    try await Task.sleep(for: .milliseconds(200))
    output.finish()
    #expect(first >= 0)
    #expect(await frames.next() == nil)
  }
}
