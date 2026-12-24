import Foundation
import Testing

@testable import HyprMacKit

@MainActor private func wait(_ watchdog: Watchdog, for status: String) async throws {
  for _ in 0..<500 where watchdog.status != status {
    try await Task.sleep(for: .milliseconds(10))
  }
  try #require(watchdog.status == status)
}

@MainActor @Test func enablingTilingAgainReplacesARecoveryProcessThatDied() async throws {
  var children: [Process] = []
  let watchdog = Watchdog(recovered: false) { _ in
    let child = try Process.run(URL(filePath: "/bin/sleep"), arguments: ["60"])
    children.append(child)
    return child
  }
  defer { watchdog.stop() }
  watchdog.start(testPID: nil)
  try await wait(watchdog, for: "armed")
  watchdog.start(testPID: nil)
  #expect(watchdog.status == "armed")
  #expect(children.count == 1)

  children[0].terminate()
  try await wait(watchdog, for: "off")
  watchdog.start(testPID: nil)
  try await wait(watchdog, for: "armed")
  #expect(children.count == 2)
}
