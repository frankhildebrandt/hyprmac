import Foundation
import Synchronization
import Testing

@testable import HyprIPC

/// A server whose handler reports the request and then answers when the test lets it.
private final class SlowServer {
  let directory = URL(filePath: "/private/tmp/" + UUID().uuidString)
  let received = DispatchSemaphore(value: 0)
  let answer = DispatchSemaphore(value: 0)
  let server: LocalServer

  init() throws {
    server = try LocalServer(directory: directory) { [received, answer] line in
      received.signal()
      answer.wait()
      return "received " + line
    }
  }

  func request() throws -> Int32 {
    let path = directory.appending(path: "control.sock").path
    let client = try LocalSocket.open(path, listening: false)
    try LocalSocket.send("quit", to: client)
    received.wait()
    return client
  }

  deinit { try? FileManager.default.removeItem(at: directory) }
}

/// The process may end right after stop, so the reply has to be on its way by then.
@Test func stoppingLetsAReplyInProgressReachItsClient() throws {
  let slow = try SlowServer()
  let client = try slow.request()
  defer { close(client) }
  DispatchQueue(label: "test.answer").asyncAfter(deadline: .now() + 0.1) {
    [answer = slow.answer] in answer.signal()
  }
  slow.server.stop()
  var arrived = pollfd(fd: client, events: Int16(POLLIN), revents: 0)
  try #require(poll(&arrived, 1, 0) == 1)
  #expect(try LocalSocket.readLine(client) == "received quit")
}

/// The handler may need the queue that is waiting in stop.
@Test func stoppingDoesNotWaitForeverForAHandlerThatNeedsTheCaller() throws {
  let slow = try SlowServer()
  let client = try slow.request()
  defer { close(client) }
  let start = ContinuousClock.now
  slow.server.stop()
  #expect(ContinuousClock.now - start < .seconds(3))
  slow.answer.signal()
}
