import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

/// A program that stands in for gh. Nothing reaches the network.
private func withTool(
  _ script: String, as program: String = "gh", patience: Double = 30,
  _ check: (WorkTool) throws -> Void
) throws {
  let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: folder) }
  let file = folder.appending(path: program)
  try ("#!/bin/sh\n" + script).write(to: file, atomically: true, encoding: .utf8)
  try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: file.path)
  try check(WorkTool(folders: ["/missing", folder.path], patience: patience))
}

@Test func theToolGetsTheQuestionAndReturnsTheAnswer() throws {
  try withTool(#"echo "$@"; echo "a hint" >&2"#) { tool in
    let answer = String(decoding: try tool.ask(.github, "{ viewer { login } }"), as: UTF8.self)
    #expect(answer == "api graphql -f query={ viewer { login } }\n")
  }
}

@Test func jiraIsOnlySearched() throws {
  try withTool(#"echo "$@""#, as: "acli") { tool in
    let answer = String(decoding: try tool.ask(.jira, "project = TEA"), as: UTF8.self)
    #expect(answer.hasPrefix("jira workitem search --paginate --json "))
    #expect(answer.hasSuffix("--jql project = TEA\n"))
  }
}

@Test func aFailureNamesItsReason() throws {
  try withTool(#"echo '{"data":null}'; echo "gh: Not signed in" >&2; exit 4"#) { tool in
    let error = #expect(throws: CommandError.self) { try tool.ask(.github, "{}") }
    #expect(error?.message == "GitHub: gh: Not signed in", "\(error?.message ?? "")")
  }
}

@Test func aToolThatHangsIsStopped() throws {
  try withTool("exec sleep 20", patience: 1) { tool in
    let start = ContinuousClock.now
    let error = #expect(throws: CommandError.self) { try tool.ask(.github, "{}") }
    #expect(error?.message.contains("did not answer") == true)
    #expect(ContinuousClock.now - start < .seconds(10))
  }
}

@Test func aMissingToolIsNamed() {
  let error = #expect(throws: CommandError.self) {
    try WorkTool(folders: ["/missing"]).ask(.github, "{}")
  }
  #expect(error?.message.contains("gh auth login") == true)
}

@Test func oneQuestionCoversAllRepositoriesAndOnlyReads() throws {
  let query = GitHubQuery.text(for: try WatchPlan("tea", #"{"github":["octo/tea","ann/cup"]}"#))
  #expect(query.hasPrefix("query"))
  #expect(query.contains(#"r0: repository(owner: "octo", name: "tea")"#))
  #expect(query.contains(#"r1: repository(owner: "ann", name: "cup")"#))
}
