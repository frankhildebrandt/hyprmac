import Foundation

struct ToolRejection: Error {}

struct MCP: Sendable {
  let oauth: OAuth
  let grant: OAuth.Grant
  private var sessionID: String?
  private var version: String?
  private var tools: Set<String> = []
  private(set) var supportsLookup = false

  var capabilities: T3Capabilities {
    T3Capabilities(
      canSend: grant.writable && tools.contains("t3_thread_send"),
      canLaunch: grant.writable && tools.contains("t3_thread_launch"))
  }

  static func connect(oauth: OAuth, grant: OAuth.Grant) async throws -> MCP {
    var mcp = MCP(oauth: oauth, grant: grant)
    let (result, response) = try await mcp.rpc(
      "initialize",
      [
        "protocolVersion": "2025-06-18", "capabilities": [String: String](),
        "clientInfo": ["name": "HyprBrowser", "version": "0.1"],
      ])
    guard let version = result["protocolVersion"] as? String,
      version == "2025-06-18",
      (result["capabilities"] as? [String: Any])?["tools"] != nil
    else { throw T3Error.invalidResponse }
    mcp.version = version
    mcp.sessionID = response.value(forHTTPHeaderField: "Mcp-Session-Id")
    _ = try await mcp.rpc("notifications/initialized", [:], notification: true)
    var cursor: String?
    var visited = Set<String>()
    repeat {
      let (list, _) = try await mcp.rpc("tools/list", cursor.map { ["cursor": $0] } ?? [:])
      guard let tools = list["tools"] as? [[String: Any]] else { throw T3Error.invalidResponse }
      mcp.tools.formUnion(tools.compactMap { $0["name"] as? String })
      if let listing = tools.first(where: { $0["name"] as? String == "t3_thread_list" }),
        let schema = listing["inputSchema"] as? [String: Any],
        let properties = schema["properties"] as? [String: Any]
      {
        mcp.supportsLookup = properties["clientRequestId"] != nil
      }
      cursor = list["nextCursor"] as? String
      if let cursor, !visited.insert(cursor).inserted || visited.count > 50 {
        throw T3Error.invalidResponse
      }
    } while cursor != nil
    guard mcp.tools.isSuperset(of: ["t3_project_list", "t3_thread_list", "t3_thread_read"]) else {
      throw T3Error.forbidden
    }
    return mcp
  }

  func call<Result: Decodable>(_ name: String, _ arguments: [String: Any]) async throws -> Result {
    let (result, _) = try await rpc("tools/call", ["name": name, "arguments": arguments])
    if let marker = result["isError"], CFGetTypeID(marker as AnyObject) != CFBooleanGetTypeID() {
      throw T3Error.invalidResponse
    }
    if result["isError"] as? Bool == true {
      if let data = Self.textContent(result), let failure = try? data.object(),
        failure["_tag"] as? String == "OrchestratorMcpFailure",
        failure["message"] is String, let code = failure["code"] as? String,
        code == "invalid_request" || code == "capability_denied"
      {
        throw ToolRejection()
      }
      throw T3Error.requestFailed
    }
    let data: Data
    if let object = result["structuredContent"] as? [String: Any] {
      data = try JSONSerialization.data(withJSONObject: object)
    } else {
      guard let text = Self.textContent(result) else { throw T3Error.invalidResponse }
      data = text
    }
    guard let output = try? JSONDecoder().decode(Result.self, from: data) else {
      throw T3Error.invalidResponse
    }
    return output
  }

  private static func textContent(_ result: [String: Any]) -> Data? {
    guard let blocks = result["content"] as? [[String: Any]], blocks.count == 1,
      blocks[0]["type"] as? String == "text", let text = blocks[0]["text"] as? String
    else { return nil }
    return Data(text.utf8)
  }

  private func rpc(_ method: String, _ params: [String: Any], notification: Bool = false)
    async throws
    -> ([String: Any], HTTPURLResponse)
  {
    let id = UUID().uuidString
    var json: [String: Any] = ["jsonrpc": "2.0", "method": method, "params": params]
    if !notification { json["id"] = id }
    var request = try URLRequest.post(oauth.endpoint, json: json)
    request.setValue("Bearer " + grant.token, forHTTPHeaderField: "Authorization")
    request.setValue("application/json, text/event-stream", forHTTPHeaderField: "Accept")
    request.setValue(sessionID, forHTTPHeaderField: "Mcp-Session-Id")
    request.setValue(version, forHTTPHeaderField: "MCP-Protocol-Version")
    let (body, response) = try await oauth.http.request(request, rpcID: notification ? nil : id)
    if notification { return ([:], response) }
    let reply = try body.object()
    guard reply["jsonrpc"] as? String == "2.0", reply["id"] as? String == id else {
      throw T3Error.invalidResponse
    }
    guard reply["error"] == nil else { throw T3Error.requestFailed }
    guard let result = reply["result"] as? [String: Any] else { throw T3Error.invalidResponse }
    return (result, response)
  }
}
