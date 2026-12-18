import Foundation

extension MCP {
  func send(_ message: String, to id: T3ThreadID) async throws {
    guard capabilities.canSend else { throw T3Error.forbidden }
    guard !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      !id.threadID.isEmpty
    else { throw T3Error.invalidInput }
    struct Check: Decodable { let thread: ThreadInfo }
    var check = id.arguments
    check["limit"] = 1
    check["maxCharsPerItem"] = 1
    let target: Check = try await call("t3_thread_read", check)
    guard target.thread.threadId == id.threadID else { throw T3Error.invalidResponse }
    guard target.thread.readOnly != true else { throw T3Error.forbidden }

    struct Receipt: Decodable {
      let threadId: String
      let delivery: String
    }
    var arguments = id.arguments
    arguments["message"] = message
    arguments["clientRequestId"] = UUID().uuidString
    let receipt: Receipt = try await call("t3_thread_send", arguments)
    guard receipt.threadId == id.threadID, !receipt.delivery.isEmpty else {
      throw T3Error.invalidResponse
    }
  }

  func launch(_ message: String, in project: T3ProjectID) async throws -> T3ThreadID {
    guard capabilities.canLaunch else { throw T3Error.forbidden }
    let title = message.trimmingCharacters(in: .whitespacesAndNewlines)
      .prefix(while: { !$0.isNewline }).prefix(72).trimmingCharacters(in: .whitespaces)
    guard !title.isEmpty,
      !project.projectID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    else { throw T3Error.invalidInput }
    struct Receipt: Decodable {
      let threadId: String
      let projectId: String
    }
    var arguments = [
      "projectId": project.projectID, "title": title, "message": message,
      "clientRequestId": UUID().uuidString,
    ]
    arguments["environmentId"] = project.environmentID
    let receipt: Receipt = try await call("t3_thread_launch", arguments)
    guard receipt.projectId == project.projectID, !receipt.threadId.isEmpty else {
      throw T3Error.invalidResponse
    }
    return T3ThreadID(environmentID: project.environmentID, threadID: receipt.threadId)
  }
}
