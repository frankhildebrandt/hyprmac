import Foundation
import HyprT3
import Testing

actor TestT3Client: T3Client {
  var readOnly = false
  var granted = true
  func restrictAccess(readOnly: Bool) {
    self.readOnly = readOnly
    granted = readOnly
  }
  var sent: [T3ThreadID] = []
  var canResume = false
  var connections = 0
  var disconnections = 0
  private var retainGrantOnFailure: Bool?
  func rejectNextReconnect(retainingGrant: Bool) { retainGrantOnFailure = retainingGrant }

  func connect() async throws -> T3Capabilities {
    connections += 1
    if let retainGrantOnFailure {
      self.retainGrantOnFailure = nil
      canResume = retainGrantOnFailure
      throw T3Error.unavailable
    }
    canResume = false
    expired = false
    return .init(canSend: granted, canLaunch: true)
  }
  func disconnect() { disconnections += 1 }
  private var searchPages: [T3Page<T3ThreadSummary>] = []
  func supplySearchPages(_ pages: [T3Page<T3ThreadSummary>]) { searchPages = pages }
  var summaryCursors: [Int?] = []
  func threadSummaries(cursor: Int?) throws -> T3Page<T3ThreadSummary> {
    summaryCursors.append(cursor)
    if expired { throw T3Error.disconnected }
    if !searchPages.isEmpty { return searchPages.removeFirst() }
    if cursor == nil { return .init(items: [], nextCursor: 100, hasOmissions: true) }
    return try .init(
      items: (1...8).map { number in
        let target = try #require(T3WebThread(link: "https://app.t3.codes/env/task-\(number)"))
        return T3ThreadSummary(thread: target, projectID: "work", title: "Design \(number)")
      }, nextCursor: nil)
  }

  var projectCursors: [Int?] = []
  func projects(cursor: Int?) -> T3Page<T3Project> {
    projectCursors.append(cursor)
    return .init(
      items: [.init(id: .init(environmentID: nil, projectID: "work"), title: "Work")],
      nextCursor: nil)
  }
  func threads(project: T3ProjectID, cursor: Int?) -> T3Page<T3Thread> {
    .init(
      items: [
        .init(
          id: .init(environmentID: nil, threadID: "abc"), title: "Private", status: "running",
          readOnly: false)
      ], nextCursor: nil)
  }
  var expired = false
  func expireSession(resumable: Bool) {
    expired = true
    canResume = resumable
  }
  func read(_ id: T3ThreadID, before: Int?) throws -> T3History {
    if expired { throw T3Error.disconnected }
    return .init(
      thread: .init(id: id, title: "Private", status: "waiting", readOnly: readOnly),
      messages: [.init(position: before == nil ? 12 : 1, role: "user", text: "Confidential")],
      earlierPosition: before == 12 ? nil : 12)
  }
  var requests: [UUID] = []
  var lookups: [UUID] = []
  func lookupLaunch(clientRequestID: UUID, in project: T3ProjectID) async throws -> T3LaunchLookup {
    lookups.append(clientRequestID)
    return .found(.init(environmentID: project.environmentID, threadID: "recovered"))
  }
  var loseReceipt = false
  func dropReceipts() { loseReceipt = true }
  func checkReceipt(_ request: UUID) throws {
    requests.append(request)
    if loseReceipt { throw T3Error.unconfirmed(clientRequestID: request) }
  }
  func send(_ message: String, to id: T3ThreadID) { Issue.record("Missing request ID") }
  func send(_ message: String, to id: T3ThreadID, clientRequestID: UUID) async throws {
    try checkReceipt(clientRequestID)
    sent.append(id)
  }
  func launch(_ message: String, in project: T3ProjectID, clientRequestID: UUID) async throws
    -> T3ThreadID
  {
    try checkReceipt(clientRequestID)
    return launch(message, in: project)
  }
  func launch(_ message: String, in project: T3ProjectID) -> T3ThreadID {
    .init(environmentID: project.environmentID, threadID: "new")
  }
}
