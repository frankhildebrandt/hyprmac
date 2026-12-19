import Foundation
import HyprIPC
import TerminalWindow
import Testing

@Test @MainActor
func scrollRequestsValidateTheirRangeAndRequireAnAvailableWindow() async throws {
  let token = UUID()
  var received: [TerminalScrollCommand] = []
  let control = try TerminalControl(
    session: token,
    scroll: { command in
      received.append(command)
      return command != .rows(2)
    },
    request: { _ in
      Issue.record("Unexpected clipboard request")
      return false
    })
  defer { control.stop() }
  func accepted(_ rows: String) async throws -> Bool {
    let line = #"{"jsonrpc":"2.0","id":9,"method":"terminal.scroll","params":{"rows":"\#(rows)"}}"#
    let response: String = try await withCheckedThrowingContinuation { reply in
      DispatchQueue(label: "ScrollRequestTests").async {
        reply.resume(with: Result { try Endpoint.terminal(getpid()).call(line, session: token) })
      }
    }
    let result = try Wire.decode(response)["result"] as? Message
    return result?["accepted"] as? Bool == true
  }
  #expect(try await accepted("top"))
  #expect(try await accepted("-42"))
  #expect(try await accepted("bottom"))
  #expect(try await !accepted("2"))
  for invalid in ["", "0", "10001", "wheel", "1.5"] {
    #expect(try await !accepted(invalid))
  }
  #expect(received == [.top, .rows(-42), .bottom, .rows(2)])
}

extension SessionTests {
  @MainActor @Test(.timeLimit(.minutes(1)))
  func scrollCommandsNavigateTheViewportWithoutSendingMouseInput() async throws {
    let (frames, report) = AsyncStream<Grid>.makeStream()
    var images = frames.makeAsyncIterator()
    let session = WindowSession(
      program: .fixture(fixture), display: { report.yield($0.grid) },
      event: { _ in report.finish() })
    defer { session.close() }
    session.resize(width: 590, height: 300, scale: 1)
    let grid = try #require(await images.next())
    let editor = TerminalEditor(session: session) { _ in Issue.record("Unexpected paste") }
    editor.send(TerminalInput("y", control: true))
    let rows = (1...(Int(grid.rows) + 3)).map { "row-\($0)" }.joined(separator: "\r\n")
    editor.send(TerminalInput("\r\u{1B}[2K\u{1B}[?1000h" + rows))
    _ = try #require(await images.next())
    for (command, expected) in [
      (TerminalScrollCommand.top, 1), (.rows(2), 3), (.bottom, 4), (.rows(-1), 3),
    ] {
      editor.scroll(command)
      editor.select(.press(clicks: 3), x: Double(grid.left + 1), y: Double(grid.top + 1))
      editor.select(.release, x: Double(grid.left + 1), y: Double(grid.top + 1))
      #expect(await session.selectedText == "row-\(expected)")
    }
  }
}
