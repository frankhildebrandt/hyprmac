package struct T3ThreadSummary: Equatable, Sendable {
  package let thread: T3WebThread
  package let projectID: String
  package let title: String

  package init(thread: T3WebThread, projectID: String, title: String) {
    self.thread = thread
    self.projectID = projectID
    self.title = title
  }
}

/// A malformed list entry must not hide valid threads on the same page.
struct SummaryRow: Decodable {
  let summary: T3ThreadSummary?

  init(from decoder: any Decoder) {
    struct Fields: Decodable {
      let threadId: String
      let projectId: String
      let title: String
      let link: String
    }
    guard let row = try? Fields(from: decoder), let thread = T3WebThread(link: row.link),
      thread.threadID.utf8.elementsEqual(row.threadId.utf8)
    else {
      summary = nil
      return
    }
    summary = T3ThreadSummary(thread: thread, projectID: row.projectId, title: row.title)
  }
}
