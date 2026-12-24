import Foundation

package protocol T3Client: Sendable {
  /// Whether an explicit reconnect can reuse the previous authorization without a new login.
  var canResume: Bool { get async }
  func connect() async throws -> T3Capabilities
  func disconnect() async
  func projects(cursor: Int?) async throws -> T3Page<T3Project>
  func threadSummaries(cursor: Int?) async throws -> T3Page<T3ThreadSummary>
  func threads(project: T3ProjectID, cursor: Int?) async throws -> T3Page<T3Thread>
  func read(_ id: T3ThreadID, before: Int?) async throws -> T3History
  func send(_ message: String, to id: T3ThreadID, clientRequestID: UUID) async throws
  func launch(_ message: String, in project: T3ProjectID, clientRequestID: UUID) async throws
    -> T3ThreadID
  func lookupLaunch(clientRequestID: UUID, in project: T3ProjectID) async throws -> T3LaunchLookup
}

package enum T3LaunchLookup: Equatable, Sendable {
  case found(T3ThreadID)
  case pendingOrUnknown
  case unsupported
}

package enum T3Error: Error, Equatable {
  case invalidEndpoint, disconnected, authorizationFailed, forbidden, unavailable, invalidResponse
  case requestFailed, invalidInput
  case unconfirmed(clientRequestID: UUID)
}

package struct T3ThreadID: Hashable, Codable, Sendable {
  package let environmentID: String?
  package let threadID: String

  package init(environmentID: String?, threadID: String) {
    self.environmentID = environmentID
    self.threadID = threadID
  }
}

package struct T3ProjectID: Hashable, Sendable {
  package let projectID: String

  package init(projectID: String) {
    self.projectID = projectID
  }
}

package struct T3Project: Equatable, Sendable {
  package let id: T3ProjectID
  package let title: String

  package init(id: T3ProjectID, title: String) {
    self.id = id
    self.title = title
  }
}

package struct T3Thread: Equatable, Sendable {
  package let id: T3ThreadID
  package let title: String
  package let status: String
  package let readOnly: Bool

  package init(id: T3ThreadID, title: String, status: String, readOnly: Bool) {
    self.id = id
    self.title = title
    self.status = status
    self.readOnly = readOnly
  }
}

package struct T3History: Equatable, Sendable {
  package let thread: T3Thread
  package let messages: [T3Message]
  package let earlierPosition: Int?

  package init(thread: T3Thread, messages: [T3Message], earlierPosition: Int?) {
    self.thread = thread
    self.messages = messages
    self.earlierPosition = earlierPosition
  }
}

package struct T3Message: Equatable, Sendable {
  package let position: Int
  package let role: String
  package let text: String
  package let createdBy: String?
  package let senderThreadID: String?
  package let creationSource: String?

  package init(
    position: Int, role: String, text: String, createdBy: String? = nil,
    senderThreadID: String? = nil, creationSource: String? = nil
  ) {
    self.createdBy = createdBy
    self.senderThreadID = senderThreadID
    self.creationSource = creationSource
    self.position = position
    self.role = role
    self.text = text
  }
}

package struct T3Capabilities: Equatable, Sendable {
  package let canSend: Bool
  package let canLaunch: Bool

  package init(canSend: Bool, canLaunch: Bool) {
    self.canSend = canSend
    self.canLaunch = canLaunch
  }
}

package struct T3Page<Item: Equatable & Sendable>: Equatable, Sendable {
  package let items: [Item]
  package let nextCursor: Int?
  package let hasOmissions: Bool

  package init(items: [Item], nextCursor: Int?, hasOmissions: Bool = false) {
    self.items = items
    self.nextCursor = nextCursor
    self.hasOmissions = hasOmissions
  }
}
