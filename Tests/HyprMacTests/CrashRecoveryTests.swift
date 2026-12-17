import Darwin
import Testing

@testable import HyprMacKit

@Test func onlyCrashSignalsRequestAnotherLaunch() {
  for signal in [SIGTRAP, SIGABRT, SIGSEGV, SIGBUS, SIGILL, SIGFPE] {
    #expect(CrashRecovery.shouldRestart(status: Int(signal) | 0x80))
    #expect(CrashRecovery.shouldRestart(status: Int(signal)))
  }
  for status in [0, 1 << 8, Int(SIGINT), Int(SIGTERM), Int(SIGKILL), Int(SIGHUP)] {
    #expect(!CrashRecovery.shouldRestart(status: status))
  }
}

@Test func rapidCrashesAreLimitedToOneAutomaticRecoveryPerMinute() {
  let now = ContinuousClock.now
  let recovery = CrashRecovery(restartedAt: now)
  #expect(recovery.delay(at: now + .seconds(15)) == .seconds(45))
  #expect(recovery.delay(at: now + .seconds(61)) == .zero)
  #expect(CrashRecovery().delay(at: now) == .zero)
}
