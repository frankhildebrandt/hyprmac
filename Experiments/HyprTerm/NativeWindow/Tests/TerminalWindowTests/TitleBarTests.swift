import Foundation
import HyprIPC
import HyprWindowing
import Testing
import os

@Test(.timeLimit(.minutes(1))) @MainActor
func onlyTheTiledTerminalHidesItsTitleBar() async throws {
  let session = UUID()
  let directory = Endpoint.desktop.directory(session: session)
  let pid = ProcessInfo.processInfo.processIdentifier
  let number = OSAllocatedUnfairLock(initialState: 42)
  let server = try LocalServer(directory: directory) { _ in
    try? Wire.encode([
      "result": [
        "enabled": true, "trusted": true,
        "windows": [
          ["pid": pid, "number": number.withLock { $0 }, "tiled": true],
          ["pid": pid + 1, "number": 42, "tiled": true],
        ] as [Message],
      ] as Message
    ])
  }
  defer { try? FileManager.default.removeItem(at: directory) }
  defer { server.stop() }
  let center = NotificationCenter()
  let (states, output) = AsyncStream<Bool>.makeStream()
  var updates = states.makeAsyncIterator()
  let tiling = WindowTiling(windowNumber: 42, session: session, center: center) { output.yield($0) }
  tiling.start()
  defer { tiling.stop() }
  #expect(await updates.next() == true)
  number.withLock { $0 = 43 }
  center.post(name: Endpoint.tilingChanged(session: session), object: nil)
  #expect(await updates.next() == false)
}
