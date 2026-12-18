import Foundation

struct ThreadInfo: Decodable {
  let threadId: String
  let title: String
  let status: String
  let readOnly: Bool?

  func thread(environmentID: String?) -> T3Thread {
    T3Thread(
      id: .init(environmentID: environmentID, threadID: threadId),
      title: title, status: status, readOnly: readOnly ?? false)
  }
}

extension MCP {
  func lookupLaunch(clientRequestID: UUID, in project: T3ProjectID) async throws -> T3LaunchLookup {
    guard supportsLookup else { return .unsupported }
    struct Result: Decodable {
      struct Match: Decodable {
        let projectId: String
        let threadId: String
      }
      let threads: [Match]
      let nextCursor: Int?
    }
    var arguments = ["projectId": project.projectID, "clientRequestId": clientRequestID.uuidString]
    arguments["environmentId"] = project.environmentID
    let result: Result = try await call("t3_thread_list", arguments)
    guard result.nextCursor == nil, result.threads.count <= 1 else { throw T3Error.invalidResponse }
    guard let match = result.threads.first else { return .pendingOrUnknown }
    guard match.projectId == project.projectID, !match.threadId.isEmpty else {
      throw T3Error.invalidResponse
    }
    return .found(T3ThreadID(environmentID: project.environmentID, threadID: match.threadId))
  }

  func projects(cursor: Int?) async throws -> T3Page<T3Project> {
    struct Result: Decodable {
      struct Project: Decodable {
        let id: String
        let title: String
      }
      let projects: [Project]
      let nextCursor: Int?
    }
    let result: Result = try await call("t3_project_list", cursor.map { ["cursor": $0] } ?? [:])
    let projects = result.projects.map {
      T3Project(id: T3ProjectID(environmentID: nil, projectID: $0.id), title: $0.title)
    }
    return T3Page(items: projects, nextCursor: result.nextCursor)
  }

  func threadSummaries(cursor: Int?) async throws -> T3Page<T3ThreadSummary> {
    struct Result: Decodable {
      struct Row: Decodable {
        let threadId: String
        let projectId: String
        let title: String
        let link: String?
      }
      let threads: [Row]
      let nextCursor: Int?
    }
    var arguments: [String: Any] = ["allProjects": true, "includeSubagents": true, "limit": 100]
    arguments["cursor"] = cursor
    let result: Result = try await call("t3_thread_list", arguments)
    let items = result.threads.compactMap { row -> T3ThreadSummary? in
      guard let link = row.link, let thread = T3WebThread(link: link),
        thread.threadID == row.threadId
      else { return nil }
      return T3ThreadSummary(thread: thread, projectID: row.projectId, title: row.title)
    }
    return T3Page(items: items, nextCursor: result.nextCursor)
  }

  func threads(project: T3ProjectID, cursor: Int?) async throws -> T3Page<T3Thread> {
    struct Result: Decodable {
      let threads: [ThreadInfo]
      let nextCursor: Int?
    }
    var arguments: [String: Any] = ["projectId": project.projectID, "includeSubagents": true]
    arguments["environmentId"] = project.environmentID
    arguments["cursor"] = cursor
    let result: Result = try await call("t3_thread_list", arguments)
    return T3Page(
      items: result.threads.map { $0.thread(environmentID: project.environmentID) },
      nextCursor: result.nextCursor)
  }
}
