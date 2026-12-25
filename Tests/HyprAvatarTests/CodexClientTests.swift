import Foundation
import HyprIPC
import Testing

@testable import HyprAvatarApp

/// A program that stands in for codex. It writes down what it is asked and answers every request.
private func withCodex(
  _ answers: String, patience: Double = 10, _ check: (CodexClient, _ log: URL) throws -> Void
) throws {
  let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: folder) }
  let (program, log) = (folder.appending(path: "codex"), folder.appending(path: "log"))
  let script = """
    #!/bin/sh
    echo "start $*" >> "\(log.path)"
    while read -r line; do
      echo "$line" >> "\(log.path)"
      id=$(printf %s "$line" | sed -n 's/.*"id":\\([0-9]*\\).*/\\1/p')
      case "$line" in
        *config/read*) echo "{\\"id\\":$id,\\"result\\":{\\"config\\":{\\"mcp_servers\\":{\\"browser\\":{}}}}}" ;;
        *thread/start*) echo "{\\"id\\":$id,\\"result\\":{\\"thread\\":{\\"id\\":\\"t1\\"}}}" ;;
        *tool/call*) \(answers) ;;
        *\"initialized\"*) ;;
        *) echo "{\\"id\\":$id,\\"result\\":{}}" ;;
      esac
    done
    """
  try script.write(to: program, atomically: true, encoding: .utf8)
  try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: program.path)
  try check(CodexClient(folders: ["/missing", folder.path], patience: patience), log)
}

private let echo =
  #"echo '{"method":"note","params":{}}'; echo "{\"id\":$id,\"result\":{\"content\":[{\"type\":\"text\",\"text\":\"done\"}]}}""#

@Test func codexCallsOnlyTheToolAndStartsNothingElseOfTheUser() throws {
  try withCodex(echo) { codex, log in
    for _ in 0..<2 {
      let answer = try codex.call("sound.list_voices", ["limit": 3])
      #expect((answer["content"] as? [Message])?.first?["text"] as? String == "done")
    }
    let lines = try String(contentsOf: log, encoding: .utf8).split(separator: "\n")
    #expect(lines.filter { $0.hasPrefix("start") }.count == 1, "one program for all calls")
    #expect(lines.first?.contains("--disable plugins app-server") == true)
    let requests = lines.dropFirst().compactMap { try? Wire.decode(String($0)) }
    func params(_ method: String) -> Message? {
      requests.first { $0["method"] as? String == method }?["params"] as? Message
    }
    let thread = try #require(params("thread/start"))
    #expect(thread["ephemeral"] as? Bool == true && thread["sandbox"] as? String == "read-only")
    let servers = (thread["config"] as? Message)?["mcp_servers"] as? Message
    #expect((servers?["browser"] as? Message)?["enabled"] as? Bool == false)
    let call = try #require(params("mcpServer/tool/call"))
    #expect(call["threadId"] as? String == "t1" && call["server"] as? String == "codex_apps")
    #expect((call["arguments"] as? Message)?["limit"] as? Int == 3)
  }
}

@Test func anErrorOfCodexNamesItsReason() throws {
  let refuse = #"echo "{\"id\":$id,\"error\":{\"code\":1,\"message\":\"Not signed in\"}}""#
  try withCodex(refuse) { codex, _ in
    let error = #expect(throws: CommandError.self) { try codex.call("sound.list_voices", [:]) }
    #expect(error?.message == "Codex: Not signed in")
  }
}

@Test func aCodexThatQuitsIsStartedAgain() throws {
  try withCodex("exit 0") { codex, log in
    for _ in 0..<2 {
      #expect(throws: CommandError.self) { try codex.call("sound.list_voices", [:]) }
    }
    let text = try String(contentsOf: log, encoding: .utf8)
    #expect(text.split(separator: "\n").filter { $0.hasPrefix("start") }.count == 2)
  }
}

@Test func aCodexThatHangsDoesNotHoldUpTheVoice() throws {
  try withCodex(":", patience: 1) { codex, _ in
    let start = ContinuousClock.now
    let error = #expect(throws: CommandError.self) { try codex.call("sound.list_voices", [:]) }
    #expect(error?.message.contains("did not answer") == true)
    #expect(ContinuousClock.now - start < .seconds(10))
  }
}

@Test func aMissingCodexIsNamed() {
  let error = #expect(throws: CommandError.self) {
    try CodexClient(folders: ["/missing"]).call("sound.list_voices", [:])
  }
  #expect(error?.message.contains("codex login") == true)
}
