public struct T3ThreadSummary: Equatable, Sendable {
  public let thread: T3WebThread
  public let projectID: String
  public let title: String

  public init(thread: T3WebThread, projectID: String, title: String) {
    self.thread = thread
    self.projectID = projectID
    self.title = title
  }
}
