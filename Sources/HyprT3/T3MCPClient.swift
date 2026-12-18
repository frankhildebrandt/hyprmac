import Foundation

public actor T3MCPClient: T3Client {
  public typealias OpenBrowser = @MainActor @Sendable (URL) -> Bool

  public let profileID: UUID
  private let endpoint: URL
  private let openBrowser: OpenBrowser

  public init(endpoint: URL, profileID: UUID, openBrowser: @escaping OpenBrowser) throws {
    guard let parts = URLComponents(url: endpoint, resolvingAgainstBaseURL: false),
      let host = parts.host?.lowercased(), !host.isEmpty, parts.percentEncodedHost == host,
      parts.scheme == "https"
        || (parts.scheme == "http" && ["localhost", "127.0.0.1", "[::1]"].contains(host)),
      parts.user == nil, parts.password == nil, parts.query == nil, parts.fragment == nil,
      parts.percentEncodedPath == "/mcp", endpoint.baseURL == nil
    else { throw T3Error.invalidEndpoint }
    self.endpoint = endpoint
    self.profileID = profileID
    self.openBrowser = openBrowser
  }

  private var pending: Task<T3Capabilities, Error>?
  private var connection: MCP?
  private var suspendedGrant: OAuth.Grant?
  private var http: HTTP?

  public var canResume: Bool { suspendedGrant != nil }

  public func connect() async throws -> T3Capabilities {
    if let connection { return connection.capabilities }
    guard pending == nil else { throw T3Error.unavailable }
    let transport = HTTP()
    http = transport
    let oauth = OAuth(endpoint: endpoint, http: transport)
    let previous = suspendedGrant
    suspendedGrant = nil
    let login = Task { try await establish(oauth, reusing: previous) }
    pending = login
    defer {
      if http === transport { pending = nil }
    }
    do {
      let capabilities = try await withTaskCancellationHandler {
        try await login.value
      } onCancel: {
        login.cancel()
      }
      guard http === transport else { throw T3Error.disconnected }
      return capabilities
    } catch {
      transport.cancel()
      if login.isCancelled || error is CancellationError { throw CancellationError() }
      if error is MCPSessionExpired { throw T3Error.disconnected }
      throw error as? T3Error ?? .invalidResponse
    }
  }

  /// The attempt owns the grant until it installs the fully initialized session.
  private func establish(_ oauth: OAuth, reusing previous: OAuth.Grant?) async throws
    -> T3Capabilities
  {
    let grant = if let previous { previous } else { try await oauth.login(open: openBrowser) }
    do {
      try Task.checkCancellation()
      let mcp = try await MCP.connect(oauth: oauth, grant: grant)
      try Task.checkCancellation()
      guard http === oauth.http else { throw T3Error.disconnected }
      connection = mcp
      return mcp.capabilities
    } catch {
      if let previous, http === oauth.http {
        switch error {
        case T3Error.disconnected: throw error
        case T3Error.unavailable, is CancellationError, is MCPSessionExpired:
          suspendedGrant = previous
          throw error
        default: break
        }
      }
      await grant.revoke()
      throw error
    }
  }

  public func disconnect() async {
    let previous = connection?.grant ?? suspendedGrant
    let attempt = pending
    clear()
    _ = await attempt?.result
    await previous?.revoke()
  }

  private func clear() {
    pending?.cancel()
    pending = nil
    http?.cancel()
    http = nil
    connection = nil
    suspendedGrant = nil
  }

  /// Stale reads can be discarded. A validated write receipt already confirms the operation.
  private func perform<Value: Sendable>(
    preservingReceipt: Bool = false,
    _ action: @Sendable (MCP) async throws -> Value
  ) async throws -> Value {
    guard let connection else { throw T3Error.disconnected }
    do {
      let result = try await action(connection)
      if preservingReceipt { return result }
      try Task.checkCancellation()
      guard connection.oauth.http === http else { throw T3Error.disconnected }
      return result
    } catch {
      if error is CancellationError { throw CancellationError() }
      if case T3Error.unconfirmed = error { throw error }
      guard connection.oauth.http === http else { throw T3Error.disconnected }
      if error is ToolRejection { throw T3Error.requestFailed }
      if error is MCPSessionExpired {
        clear()
        suspendedGrant = connection.grant
        throw T3Error.disconnected
      }
      if error as? T3Error == .disconnected { clear() }
      throw error as? T3Error ?? .invalidResponse
    }
  }

  public func projects(cursor: Int?) async throws -> T3Page<T3Project> {
    try await perform { try await $0.projects(cursor: cursor) }
  }

  public func threadSummaries(cursor: Int?) async throws -> T3Page<T3ThreadSummary> {
    try await perform { try await $0.threadSummaries(cursor: cursor) }
  }

  public func threads(project: T3ProjectID, cursor: Int?) async throws -> T3Page<T3Thread> {
    try await perform { try await $0.threads(project: project, cursor: cursor) }
  }

  public func read(_ id: T3ThreadID, before: Int?) async throws -> T3History {
    try await perform { try await $0.read(id, before: before) }
  }

  public func send(_ message: String, to id: T3ThreadID) async throws {
    try await send(message, to: id, clientRequestID: UUID())
  }

  public func send(_ message: String, to id: T3ThreadID, clientRequestID: UUID) async throws {
    try await perform(preservingReceipt: true) {
      try await $0.send(message, to: id, clientRequestID: clientRequestID)
    }
  }

  public func lookupLaunch(clientRequestID: UUID, in project: T3ProjectID) async throws
    -> T3LaunchLookup
  {
    try await perform { try await $0.lookupLaunch(clientRequestID: clientRequestID, in: project) }
  }

  public func launch(_ message: String, in project: T3ProjectID) async throws -> T3ThreadID {
    try await launch(message, in: project, clientRequestID: UUID())
  }

  public func launch(_ message: String, in project: T3ProjectID, clientRequestID: UUID) async throws
    -> T3ThreadID
  {
    try await perform(preservingReceipt: true) {
      try await $0.launch(message, in: project, clientRequestID: clientRequestID)
    }
  }
}
