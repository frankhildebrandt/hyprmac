import Foundation
import HyprIPC
import TerminalWindow
import Testing

@Test @MainActor
func theLastWindowCanLeaveTheDesktopAndReopenWithTheSameSession() throws {
  let group = TerminalWindows<TestWindow>()
  let window = TestWindow()
  try #require(group.beginOpening())
  group.finishOpening { window }
  window.focused = true
  let first = try #require(group.sessions.first)
  #expect(first.state == .current)
  #expect(!group.shouldShowPickerOnReopen)
  try #require(group.backgroundFocused())
  #expect(group.focused == nil)
  #expect(!group.isEmpty)
  #expect(group.shouldShowPickerOnReopen)
  #expect(group.sessions.first?.state == .background)
  #expect(group.sessions.first?.id == first.id)
  try #require(group.activate(first.id))
  #expect(group.focused === window)
  #expect(group.sessions == [first])
  #expect(!group.shouldShowPickerOnReopen)
  #expect(window.requested == 0)
  group.closed(window)
  #expect(!group.shouldShowPickerOnReopen)
  #expect(!group.activate(first.id))
}

@Test @MainActor
func appQuitChecksHiddenJobsAndDoesNotLetTheDockInterceptTheDecision() throws {
  let group = TerminalWindows<TestWindow>()
  let window = TestWindow()
  try #require(group.beginOpening())
  group.finishOpening { window }
  window.focused = true
  try #require(group.backgroundFocused())
  let session = try #require(group.sessions.first)
  #expect(!group.requestQuit())
  #expect(window.quitting)
  #expect(!group.shouldShowPickerOnReopen)
  #expect(!group.activate(session.id))
  group.keptOpen(window)
  #expect(group.activate(session.id))
  #expect(group.closeFocused())
  #expect(!window.quitting)
}

@Test @MainActor
func sessionCommandsListOnlyOpaqueMetadataAndBringBackTheSelectedWindow() async throws {
  let group = TerminalWindows<TestWindow>()
  let window = TestWindow()
  try #require(group.beginOpening())
  group.finishOpening { window }
  window.focused = true
  let token = UUID()
  let control = try TerminalControl(
    session: token, sessions: { command in group.perform(command, show: { true }) },
    request: { _ in false })
  defer { control.stop() }
  func call(_ verb: String, _ params: String = "{}") async throws -> Message {
    let line = #"{"jsonrpc":"2.0","id":9,"method":"terminal.session.\#(verb)","params":\#(params)}"#
    let response: String = try await withCheckedThrowingContinuation { reply in
      DispatchQueue(label: "SessionRequestTests").async {
        reply.resume(with: Result { try Endpoint.terminal(getpid()).call(line, session: token) })
      }
    }
    return try Wire.decode(response)
  }
  #expect(try await call("show")["result"] != nil)
  #expect(try await call("background")["result"] != nil)
  #expect(window.inBackground)
  let listing = try await call("list")
  let result = try #require(listing["result"] as? Message)
  let rows = try #require(result["sessions"] as? [Message])
  let row = try #require(rows.first)
  #expect(Set(row.keys) == ["id", "number", "state"])
  #expect(row["state"] as? String == "background")
  let id = try #require(row["id"] as? String)
  #expect(try await call("activate", #"{"id":1}"#)["error"] != nil)
  #expect(try await call("activate", #"{"id":"\#(UUID())"}"#)["error"] != nil)
  #expect(window.inBackground)
  #expect(try await call("activate", #"{"id":"\#(id)"}"#)["result"] != nil)
  #expect(group.focused === window)
  group.closed(window)
  #expect(try await call("activate", #"{"id":"\#(id)"}"#)["error"] != nil)
}

@Test @MainActor
func theLastUsedAlternativeComesFirstWithoutRenumberingTheSessions() throws {
  let group = TerminalWindows<TestWindow>()
  let a = TestWindow()
  let b = TestWindow()
  let c = TestWindow()
  for window in [a, b, c] {
    try #require(group.beginOpening())
    group.finishOpening { window }
  }
  let original = try #require(group.id(for: a))
  group.didFocus(a)
  group.didFocus(b)
  b.focused = true
  let picker = SessionPicker(sessions: group.sessions)
  #expect(picker.selection == original)
  #expect(picker.matches.map { $0.session.number } == [1, 3, 2])
  group.closed(a)
  group.didFocus(a)
  #expect(group.id(for: a) == nil)
  #expect(group.sessions.count == 2)
}
