import Foundation
import Testing
import TmuxProbe

private final class Anchor {}

private var fixture: URL {
  Bundle(for: Anchor.self).bundleURL.deletingLastPathComponent().appendingPathComponent("Fixture")
}

private func start() throws -> Probe {
  return try Probe(fixture: fixture)
}

@Test func readsInitialScreenThroughClient() throws {
  _ = try start()
}

@Test func recoversLiveAlternateScreenWithCursor() throws {
  let probe = try start()
  let recovery = try probe.recover()
  #expect(recovery.state == "1:12:6")
  #expect(recovery.offline.contains("OFFLINE-Ω界-"))
  #expect(!recovery.offline.contains("BEFORE"))
}

@Test func childSeesResizeAndOneKeyAfterReconnect() throws {
  let probe = try start()
  _ = try probe.recover()
  #expect(try probe.resizeAndType().contains("80x24-count=1!"))
}

@Test func leavingAlternateScreenRestoresOriginalText() throws {
  let probe = try start()
  _ = try probe.recover()
  #expect(try probe.normalScreen() == "READY-120x40")
}

@Test func boundedHistoryKeepsRecentLines() throws {
  let result = try start().flood()
  #expect((1...1000).contains(result.history))
  #expect(result.first > 1)
  #expect(result.lastArchived == 9961)
}

@Test func reportsChildExitAndRemovesSocketDirectory() throws {
  let probe = try start()
  #expect(try probe.finish() == "17")
}

@Test func nearestRankRoundsUpAndUsesOneBasedRanks() {
  let samples = Samples((1...21).reversed().map { Duration.milliseconds($0) })
  #expect(samples.percentile(50) == .milliseconds(11))
  #expect(samples.percentile(95) == .milliseconds(20))
}

@Test func countsOnlyMeasuredEchoReplies() throws {
  let samples = try start().echo()
  #expect(samples.values.count == 100)
  #expect(samples.values.allSatisfy { $0 > .zero })
}

@Test func everyNewClientReadsTheCurrentFrame() throws {
  let report = try start().recover(attempts: 3)
  #expect(report.attaches.values.count == 3)
  #expect(report.attaches.values.allSatisfy { $0 > .zero })
}

@Test func detachedMemorySeparatesServerAndChild() throws {
  let memory = try start().idleMemory()
  #expect(memory.serverKiB > 0)
  #expect(memory.childKiB > 0)
}

@Test func completeRunMeasuresAtOriginalDimensionsAfterResize() throws {
  let report = try run(fixture: fixture)
  #expect(report.contains("attach n=20"))
  #expect(report.contains("echo n=100"))
  #expect(report.contains("history=971 [8991...9961] visible=39 [9962...10000] contiguous"))
  #expect(report.contains("exit=17"))
}
