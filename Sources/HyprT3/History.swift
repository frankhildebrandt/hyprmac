private struct HistoryPage: Decodable {
  struct Item: Decodable {
    let itemId: String
    let position: Int
    let type: String
    let createdBy: String?
    let senderThreadId: String?
    let creationSource: String?
    let text: String?
    let textTruncated: Bool
    let nextTextOffset: Int?

    var role: String {
      switch type {
      case "assistant_message": "assistant"
      case "user_message": "user"
      default: type
      }
    }
  }

  let thread: ThreadInfo
  let items: [Item]
  let earlierPosition: Int?
}

extension T3ThreadID {
  var arguments: [String: Any] {
    var values = ["threadId": threadID]
    values["environmentId"] = environmentID
    return values
  }
}

extension MCP {
  func read(_ id: T3ThreadID, before: Int?) async throws -> T3History {
    var arguments = id.arguments
    arguments["beforePosition"] = before
    arguments["view"] = "messages"
    arguments["maxCharsPerItem"] = 20_000
    let page: HistoryPage = try await call("t3_thread_read", arguments)
    guard page.thread.threadId == id.threadID else { throw T3Error.invalidResponse }
    var messages: [T3Message] = []
    for item in page.items.sorted(by: { $0.position < $1.position }) {
      let text = try await complete(item, in: id)
      messages.append(
        T3Message(
          position: item.position, role: item.role, text: text,
          createdBy: item.createdBy, senderThreadID: item.senderThreadId,
          creationSource: item.creationSource))
    }
    return T3History(
      thread: page.thread.thread(environmentID: id.environmentID),
      messages: messages, earlierPosition: page.earlierPosition)
  }

  /// T3 offsets are server cursors. Never derive them from Swift character counts.
  private func complete(_ item: HistoryPage.Item, in id: T3ThreadID) async throws -> String {
    var current = item
    var text = item.text ?? ""
    var offset = 0
    var remaining = 128
    while current.textTruncated {
      guard let next = current.nextTextOffset, next > offset, remaining > 0 else {
        throw T3Error.invalidResponse
      }
      remaining -= 1
      offset = next
      var arguments = id.arguments
      arguments["itemId"] = item.itemId
      arguments["textOffset"] = next
      arguments["maxCharsPerItem"] = 20_000
      let page: HistoryPage = try await call("t3_thread_read", arguments)
      guard page.thread.threadId == id.threadID, page.items.count == 1,
        let part = page.items.first, part.itemId == item.itemId, part.position == item.position,
        part.type == item.type, let fragment = part.text, !fragment.isEmpty
      else { throw T3Error.invalidResponse }
      text += fragment
      current = part
    }
    return text
  }
}
