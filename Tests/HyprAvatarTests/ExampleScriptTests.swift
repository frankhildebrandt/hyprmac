import Foundation
import HyprAvatarControl
import Testing

private let examples = URL(filePath: #filePath).deletingLastPathComponent()
  .appending(path: "../../Examples").standardized

/// Runs an example with a stand-in for `hyprmacctl` that only writes down its last argument.
private func run(
  _ script: String, _ arguments: [String] = [], input: String = "", stageCode: Int = 0
) throws -> (code: Int32, notice: [String: Any]) {
  let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: folder) }
  let control = folder.appending(path: "hyprmacctl")
  let received = folder.appending(path: "received")
  try "#!/bin/sh\nprintf %s \"$4\" > '\(received.path)'\nexit \(stageCode)\n"
    .write(to: control, atomically: true, encoding: .utf8)
  try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: control.path)

  let process = Process()
  let pipe = Pipe()
  process.executableURL = URL(filePath: "/bin/sh")
  process.arguments = [examples.appending(path: script).path] + arguments
  process.environment = ["PATH": folder.path + ":/usr/bin:/bin"]
  process.standardInput = pipe
  try process.run()
  try pipe.fileHandleForWriting.write(contentsOf: Data(input.utf8))
  try pipe.fileHandleForWriting.close()
  process.waitUntilExit()

  let notice = try String(contentsOf: received, encoding: .utf8)
  _ = try AvatarCommand.validated(["avatar.notice.set", notice])
  let fields = try JSONSerialization.jsonObject(with: Data(notice.utf8)) as? [String: Any]
  return (process.terminationStatus, fields ?? [:])
}

@Suite struct ExampleScriptTests {
  @Test func aQuestionOfClaudeCodeBecomesAMessage() throws {
    let long = String(repeating: "Darf ich? ", count: 60)
    let (code, notice) = try run(
      "avatar-claude-hook.sh",
      input: """
        {"session_id":"ab-12","cwd":"/Users/me/tea \\"shop\\"","hook_event_name":"Notification",
         "message":"\(long)"}
        """)
    #expect(code == 0)
    #expect(notice["title"] as? String == "tea \"shop\"")
    #expect(notice["kind"] as? String == "message")
  }

  /// The same notice changes, so that a finished session shows no old question.
  @Test func theEndOfATurnReplacesTheQuestion() throws {
    func notice(_ event: String) throws -> [String: Any] {
      try run(
        "avatar-claude-hook.sh",
        input: #"{"session_id":"ab-12","cwd":"/tea","hook_event_name":"\#(event)","message":"?"}"#
      ).notice
    }
    let end = try notice("Stop")
    #expect(end["kind"] as? String == "success")
    #expect(end["id"] as? String == (try notice("Notification")["id"] as? String))
  }

  @Test func aMissingStageDoesNotDisturbClaudeCode() throws {
    let input = #"{"session_id":"ab","cwd":"/tea","hook_event_name":"Stop"}"#
    #expect(try run("avatar-claude-hook.sh", input: input, stageCode: 2).code == 0)
  }

  @Test(arguments: [("true", 0, "success"), ("false", 1, "error")])
  func aCommandReportsItsEndAndKeepsItsCode(_ name: String, _ code: Int32, _ kind: String) throws {
    let result = try run("avatar-run.sh", [name, "a \"b\""], stageCode: 2)
    #expect(result.code == code)
    #expect(result.notice["title"] as? String == "\(name) a \"b\"")
    #expect(result.notice["kind"] as? String == kind)
  }
}
