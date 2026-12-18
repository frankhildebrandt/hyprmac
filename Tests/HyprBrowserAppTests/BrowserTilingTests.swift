import Foundation
import HyprBrowserApp
import HyprIPC
import Testing
import os

@Test func browserUsesOnlyItsOwnActivelyTiledWindowNumbers() async throws {
  let session = UUID()
  let directory = Endpoint.desktop.directory(session: session)
  let pid = ProcessInfo.processInfo.processIdentifier
  let server = try LocalServer(directory: directory) { line in
    #expect((try? Wire.decode(line)["method"] as? String) == "desktop.status")
    return try? Wire.encode([
      "jsonrpc": "2.0", "id": 1,
      "result": [
        "enabled": true, "trusted": true,
        "windows": [
          ["pid": pid, "number": 15, "tiled": true],
          ["pid": pid, "number": 16, "tiled": false],
          ["pid": pid + 1, "number": 17, "tiled": true],
        ] as [Message],
      ] as Message,
    ])
  }
  defer {
    server.stop()
    try? FileManager.default.removeItem(at: directory)
  }
  let tiles = await BrowserTiling.read(session: session)
  #expect(tiles == [15])
}

@Test @MainActor func theBrowserRechecksTilingAfterChangesAndFallsBackOnDisconnect() async throws {
  let session = UUID()
  let directory = Endpoint.desktop.directory(session: session)
  let pid = ProcessInfo.processInfo.processIdentifier
  let enabled = OSAllocatedUnfairLock(initialState: true)
  let server = try LocalServer(directory: directory) { _ in
    try? Wire.encode([
      "result": [
        "enabled": enabled.withLock { $0 }, "trusted": true,
        "windows": [["pid": pid, "number": 44, "tiled": true] as Message],
      ] as Message
    ])
  }
  defer { try? FileManager.default.removeItem(at: directory) }
  let center = NotificationCenter()
  var updates: [Set<Int>] = []
  let observer = BrowserTiling(session: session, center: center) { updates.append($0) }
  observer.start()
  defer { observer.stop() }
  func expectUpdate(_ expected: Set<Int>) async throws {
    for _ in 0..<100 where updates.isEmpty { try await Task.sleep(for: .milliseconds(10)) }
    #expect(updates == [expected])
    updates.removeAll()
  }
  try await expectUpdate([44])
  for value in [false, true] {
    enabled.withLock { $0 = value }
    center.post(name: Endpoint.tilingChanged(session: session), object: nil)
    try await expectUpdate(value ? [44] : [])
  }
  server.stop()
  for _ in 0..<100
  where FileManager.default.fileExists(
    atPath: directory.appendingPathComponent("control.sock").path)
  {
    try await Task.sleep(for: .milliseconds(10))
  }
  observer.refresh()
  try await expectUpdate([])
}
