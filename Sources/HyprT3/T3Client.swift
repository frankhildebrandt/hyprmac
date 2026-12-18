import Foundation

public protocol T3Client: Sendable {
  /// Whether an explicit reconnect can reuse the previous authorization without a new login.
  var canResume: Bool { get async }
  func connect() async throws -> T3Capabilities
  func disconnect() async
  func projects(cursor: Int?) async throws -> T3Page<T3Project>
  func threadSummaries(cursor: Int?) async throws -> T3Page<T3ThreadSummary>
  func threads(project: T3ProjectID, cursor: Int?) async throws -> T3Page<T3Thread>
  func read(_ id: T3ThreadID, before: Int?) async throws -> T3History
  func send(_ message: String, to id: T3ThreadID) async throws
  func send(_ message: String, to id: T3ThreadID, clientRequestID: UUID) async throws
  func launch(_ message: String, in project: T3ProjectID) async throws -> T3ThreadID
  func launch(_ message: String, in project: T3ProjectID, clientRequestID: UUID) async throws
    -> T3ThreadID
  func lookupLaunch(clientRequestID: UUID, in project: T3ProjectID) async throws -> T3LaunchLookup
}

/// Clients must opt in to resuming a grant and supporting explicit request IDs.
extension T3Client {
  public var canResume: Bool { false }

  public func threadSummaries(cursor: Int?) async throws -> T3Page<T3ThreadSummary> {
    throw T3Error.unavailable
  }

  public func lookupLaunch(clientRequestID: UUID, in project: T3ProjectID) async throws
    -> T3LaunchLookup
  {
    .unsupported
  }

  public func send(_ message: String, to id: T3ThreadID, clientRequestID: UUID) async throws {
    throw T3Error.invalidInput
  }

  public func launch(_ message: String, in project: T3ProjectID, clientRequestID: UUID) async throws
    -> T3ThreadID
  {
    throw T3Error.invalidInput
  }
}

public enum T3LaunchLookup: Equatable, Sendable {
  case found(T3ThreadID)
  case pendingOrUnknown
  case unsupported
}

public enum T3Error: Error, Equatable {
  case invalidEndpoint, disconnected, authorizationFailed, forbidden, unavailable, invalidResponse
  case requestFailed, invalidInput
  case unconfirmed(clientRequestID: UUID)
}

public struct T3ThreadID: Hashable, Codable, Sendable {
  public let environmentID: String?
  public let threadID: String

  public init(environmentID: String?, threadID: String) {
    self.environmentID = environmentID
    self.threadID = threadID
  }
}

public struct T3ProjectID: Hashable, Codable, Sendable {
  public let environmentID: String?
  public let projectID: String

  public init(environmentID: String?, projectID: String) {
    self.environmentID = environmentID
    self.projectID = projectID
  }
}

public struct T3Project: Equatable, Sendable {
  public let id: T3ProjectID
  public let title: String

  public init(id: T3ProjectID, title: String) {
    self.id = id
    self.title = title
  }
}

public struct T3Thread: Equatable, Sendable {
  public let id: T3ThreadID
  public let title: String
  public let status: String
  public let readOnly: Bool

  public init(id: T3ThreadID, title: String, status: String, readOnly: Bool) {
    self.id = id
    self.title = title
    self.status = status
    self.readOnly = readOnly
  }
}

public struct T3History: Equatable, Sendable {
  public let thread: T3Thread
  public let messages: [T3Message]
  public let earlierPosition: Int?

  public init(thread: T3Thread, messages: [T3Message], earlierPosition: Int?) {
    self.thread = thread
    self.messages = messages
    self.earlierPosition = earlierPosition
  }
}

public struct T3Message: Equatable, Sendable {
  public let position: Int
  public let role: String
  public let text: String
  public let createdBy: String?
  public let senderThreadID: String?
  public let creationSource: String?

  public init(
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

public struct T3Capabilities: Equatable, Sendable {
  public let canSend: Bool
  public let canLaunch: Bool

  public init(canSend: Bool, canLaunch: Bool) {
    self.canSend = canSend
    self.canLaunch = canLaunch
  }
}

public struct T3Page<Item: Equatable & Sendable>: Equatable, Sendable {
  public let items: [Item]
  public let nextCursor: Int?
  public let hasOmissions: Bool

  public init(items: [Item], nextCursor: Int?, hasOmissions: Bool = false) {
    self.items = items
    self.nextCursor = nextCursor
    self.hasOmissions = hasOmissions
  }
}
