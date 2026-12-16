import Testing

@testable import WindowAnimation

@Test func pausesHalfASecondAfterTheFirstImage() {
  var activity = CornerActivity()
  #expect(!activity.shouldPause(at: 10))
  let first = activity.receive([1], at: 10)
  #expect(first)
  #expect(!activity.shouldPause(at: 10.49))
  #expect(activity.shouldPause(at: 10.5))
}

@Test func unchangedFramesDoNotKeepTheStreamAlive() {
  var activity = CornerActivity()
  _ = activity.receive([1], at: 10)
  let changed = activity.receive([1], at: 10.4)
  #expect(!changed)
  #expect(activity.shouldPause(at: 10.5))
}

@Test func ignoresSmallColorDifferencesUntilTheStripChanges() {
  var activity = CornerActivity()
  _ = activity.receive([0xff11_2233], at: 0)
  let noise = activity.receive([0xff13_2031], at: 1)
  #expect(!noise)
  let wake = activity.receive([0xff14_2233], at: 2)
  #expect(wake)
  #expect(!activity.shouldPause(at: 2))
}
