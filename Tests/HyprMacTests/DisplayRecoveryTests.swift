import CoreGraphics
import Testing

@testable import HyprMacKit

private let area = CGRect(x: 0, y: 0, width: 1440, height: 900)

@Test func aMissingDisplayUUIDRejectsTheEntireScanBeforeQueryingSpaces() {
  let scan = DisplaySnapshot([("internal", area), (nil, area)]) { _ in
    Issue.record("The scan must have a stable ID for every screen")
    return nil
  }
  #expect(scan == nil)
}

private func reading(_ name: String = "internal", extra: String? = nil) throws -> DisplaySnapshot {
  let displays = [name, extra].compactMap { $0 }
  let rows: [Object] = displays.enumerated().map { index, display in
    let space: Object = ["ManagedSpaceID": index + 1, "type": 0, "uuid": "\(display)-space"]
    return ["Display Identifier": display, "Current Space": space, "Spaces": [space]]
  }
  return try #require(
    DisplaySnapshot(displays.map { ($0, area) }) { MissionControl(rows, displays: $0) })
}

@Test func anInterruptedMonitorChangeRequiresTwoMatchingReadingsBeforeReflow() throws {
  let initial = try reading("internal", extra: "external")
  let disconnected = try reading()
  let now = ContinuousClock.now
  var monitor = DisplayRecovery()
  #expect(monitor.accept(initial, at: now) == true)
  #expect(monitor.accept(disconnected, at: now) == false)
  #expect(monitor.accept(disconnected, at: now + .milliseconds(50)) == false)
  #expect(monitor.accept(nil, at: now + .seconds(1)) == false)
  #expect(monitor.accept(disconnected, at: now + .seconds(2)) == false)
  #expect(monitor.confirmed == initial)
  #expect(monitor.accept(disconnected, at: now + .seconds(3)) == true)
  #expect(monitor.confirmed == disconnected)
}

@Test func noDisplayEventsCanEndSleepOrShortenTheWakeGracePeriod() throws {
  let normal = try reading("internal", extra: "external")
  let temporary = try reading()
  let now = ContinuousClock.now
  var monitor = DisplayRecovery()
  #expect(monitor.accept(normal, at: now) == true)
  monitor.sleep()
  monitor.invalidate()
  #expect(monitor.accept(temporary, at: now + .seconds(10)) == false)
  #expect(monitor.accept(temporary, at: now + .seconds(20)) == false)
  monitor.wake(at: now + .seconds(21))
  monitor.invalidate()
  #expect(monitor.accept(temporary, at: now + .seconds(22)) == false)
  #expect(monitor.accept(temporary, at: now + .seconds(25)) == false)
  #expect(monitor.confirmed == normal)
  #expect(monitor.accept(normal, at: now + .seconds(26)) == false)
  #expect(monitor.accept(normal, at: now + .seconds(27)) == true)
}
