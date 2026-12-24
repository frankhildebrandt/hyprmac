import Foundation
import HyprIPC
import TerminalWindow
import Testing

@Test @MainActor
func externalEditsCanOnlyAskForAnInteractiveDecisionInAFocusedTerminal() async throws {
  let session = UUID()
  let directory = Endpoint.terminal(getpid()).directory(session: session)
  let decisions = ApprovalRequests()
  let control = try TerminalControl(session: session) { action in
    decisions.ask(action)
  }
  defer { control.stop() }
  let wrong = try await terminalReply("desktop.status", session: session)
  #expect(wrong["error"] != nil)
  let payload = try await terminalReply(
    "terminal.paste", #"{"text":"do not send"}"#, session: session)
  #expect(payload["error"] != nil)
  #expect(decisions.actions.isEmpty)
  let inactive = try await terminalReply("terminal.copy", session: session)
  #expect(inactive["error"] != nil)
  decisions.focused = true
  for verb in ["copy", "paste"] {
    let response = try await terminalReply("terminal." + verb, session: session)
    #expect(response["result"] as? [String: Bool] == ["accepted": true])
  }
  #expect(decisions.actions == [.copy, .paste])
  control.stop()
  #expect(!FileManager.default.fileExists(atPath: directory.path))
}

@MainActor private final class ApprovalRequests {
  var focused = false
  var actions: [TerminalCommand] = []
  func ask(_ action: TerminalCommand) -> Bool {
    guard focused else { return false }
    actions.append(action)
    return true
  }
}

@Test @MainActor
func stoppingAnOldWindowLeavesAReplacementEndpointAlone() throws {
  let session = UUID()
  let directory = Endpoint.terminal(getpid()).directory(session: session)
  let original = directory.appendingPathExtension("previous")
  defer { try? FileManager.default.removeItem(at: original) }
  let first = try TerminalControl(session: session) { _ in false }
  defer { first.stop() }
  try FileManager.default.moveItem(at: directory, to: original)
  let replacement = try TerminalControl(session: session) { _ in false }
  defer { replacement.stop() }
  first.stop()
  #expect(FileManager.default.fileExists(atPath: directory.appending(path: "server.lock").path))
}

@Test @MainActor
func thePrivateSocketRoutesViewActionsWithoutTriggeringClipboardRequests() async throws {
  let session = UUID()
  var actions: [TerminalViewCommand] = []
  let active = ApprovalRequests()
  let control = try TerminalControl(
    session: session,
    view: { action in
      guard active.focused else { return false }
      actions.append(action)
      return true
    },
    request: { _ in
      Issue.record("Unexpected clipboard action")
      return false
    })
  defer { control.stop() }
  func request(_ verb: String, _ params: String) async throws -> Message {
    try await terminalReply("terminal.view." + verb, params, session: session)
  }
  let inactive = try await request("save", "{}")
  #expect(inactive["error"] != nil)
  #expect(actions.isEmpty)
  active.focused = true
  let invalid = try await request("set", #"{"key":"font_size","value":"500"}"#)
  #expect(invalid["error"] != nil)
  #expect(actions.isEmpty)
  let open = try await request("open", #"{"section":"font"}"#)
  #expect(open["result"] as? [String: Bool] == ["accepted": true])
  _ = try await request("set", #"{"key":"font_size","value":"22"}"#)
  _ = try await request("shader", #"{"shader":"water","parameter":"speed","value":"0.5"}"#)
  _ = try await request("save", "{}")
  _ = try await request("reset", "{}")
  _ = try await request("restore", "{}")
  #expect(
    actions == [
      .open(.font), .set(.size, "22"), .shader("water", "speed", 0.5), .save, .reset, .restore,
    ])
}

@MainActor @Test func terminalUpdateStatusDoesNotRequireAFrontWindow() async throws {
  let session = UUID()
  let control = try TerminalControl(session: session) { _ in
    Issue.record("Unexpected terminal input")
    return false
  }
  defer { control.stop() }
  let reply = try await terminalReply("terminal.update.status", session: session)
  let result = try #require(reply["result"] as? Message)
  #expect(result["available"] as? Bool == false)
}
