import Foundation
import HyprIPC
import TerminalWindow
import Testing

@Test @MainActor
func eachExplicitRequestOpensOneWindowOnTheSameTerminalEndpoint() async throws {
  let session = UUID()
  let requests = WindowRequests()
  let control = try TerminalControl(
    session: session, window: { requests.receive($0) }, request: { _ in false })
  defer { control.stop() }
  for _ in 0..<3 {
    try await TerminalWindowCommand.new.send(to: getpid(), session: session)
  }
  #expect(requests.received == [.new, .new, .new])
}

@Test @MainActor
func aColdLaunchCanRegisterItsEndpointAfterTheRequestStarts() async throws {
  let session = UUID()
  let requests = WindowRequests()
  let sending = Task.immediate {
    try await TerminalWindowCommand.new.send(to: getpid(), session: session)
  }
  try await Task.sleep(for: .milliseconds(50))
  let control = try TerminalControl(
    session: session, window: { requests.receive($0) }, request: { _ in false })
  defer { control.stop() }
  try await sending.value
  #expect(requests.received == [.new])
}

@Test @MainActor
func aCloseRequestNeverForcesShutdownOrNamesAnotherWindow() async throws {
  let session = UUID()
  let requests = WindowRequests()
  let control = try TerminalControl(
    session: session, window: { requests.receive($0) }, request: { _ in false })
  defer { control.stop() }
  let line = #"{"jsonrpc":"2.0","id":9,"method":"app.close_terminal","params":{"force":true}}"#
  let response: String = try await withCheckedThrowingContinuation { reply in
    DispatchQueue(label: "WindowRequestTests").async {
      reply.resume(with: Result { try Endpoint.terminal(getpid()).call(line, session: session) })
    }
  }
  #expect(try Wire.decode(response)["error"] != nil)
  #expect(requests.received.isEmpty)
  try await TerminalWindowCommand.close.send(to: getpid(), session: session)
  #expect(requests.received == [.close])
}

@Test @MainActor
func losingAnAcknowledgementNeverRepeatsAnOpen() async throws {
  let session = UUID()
  let requests = WindowRequests()
  let directory = Endpoint.terminal(getpid()).directory(session: session)
  let server = try LocalServer(directory: directory, temporary: true) { _ in
    _ = DispatchQueue.main.sync { requests.receive(.new) }
    return nil
  }
  defer { server.stop() }
  await #expect(throws: CommandError.self) {
    try await TerminalWindowCommand.new.send(to: getpid(), session: session)
  }
  #expect(requests.received == [.new])
}

@MainActor private final class WindowRequests {
  var received: [TerminalWindowCommand] = []
  func receive(_ command: TerminalWindowCommand) -> Bool {
    received.append(command)
    return true
  }
}
