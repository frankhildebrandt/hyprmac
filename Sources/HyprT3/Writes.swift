import Foundation

extension MCP {
  func send(_ message: String, to id: T3ThreadID, clientRequestID: UUID) async throws {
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
    let receipt: Receipt = try await write("t3_thread_send", arguments, clientRequestID)
    guard receipt.threadId == id.threadID,
      ["started", "queued", "steered", "restarted"].contains(receipt.delivery)
    else {
      throw T3Error.unconfirmed(clientRequestID: clientRequestID)
    }
  }

  func launch(_ message: String, in project: T3ProjectID, clientRequestID: UUID) async throws
    -> T3ThreadID
  {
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
    ]
    arguments["environmentId"] = project.environmentID
    let receipt: Receipt = try await write("t3_thread_launch", arguments, clientRequestID)
    guard receipt.projectId == project.projectID, !receipt.threadId.isEmpty else {
      throw T3Error.unconfirmed(clientRequestID: clientRequestID)
    }
    return T3ThreadID(environmentID: project.environmentID, threadID: receipt.threadId)
  }

  /// Once the write starts, a transport failure cannot rule out server-side acceptance.
  private func write<Receipt: Decodable>(
    _ name: String, _ arguments: [String: Any], _ id: UUID
  ) async throws -> Receipt {
    try Task.checkCancellation()
    var request = arguments
    request["clientRequestId"] = id.uuidString
    do {
      return try await call(name, request)
    } catch is ToolRejection {
      throw T3Error.requestFailed
    } catch let error as T3Error where error == .disconnected || error == .forbidden {
      throw error
    } catch let error as MCPSessionExpired {
      throw error
    } catch {
      throw T3Error.unconfirmed(clientRequestID: id)
    }
  }
}
