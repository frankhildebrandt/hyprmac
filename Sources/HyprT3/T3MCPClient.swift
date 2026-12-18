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

  public func connect() async throws -> T3Capabilities { throw T3Error.unavailable }
  public func disconnect() {}

  public func projects(cursor: Int?) async throws -> T3Page<T3Project> {
    throw T3Error.disconnected
  }

  public func threads(project: T3ProjectID, cursor: Int?) async throws -> T3Page<T3Thread> {
    throw T3Error.disconnected
  }

  public func read(_ id: T3ThreadID, before: Int?) async throws -> T3History {
    throw T3Error.disconnected
  }

  public func send(_ message: String, to id: T3ThreadID) async throws {
    throw T3Error.disconnected
  }

  public func launch(_ message: String, in project: T3ProjectID) async throws -> T3ThreadID {
    throw T3Error.disconnected
  }
}
