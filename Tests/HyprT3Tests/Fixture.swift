import CryptoKit
import Foundation
import HyprT3
import Network
import Synchronization
import Testing

typealias Object = [String: Any]

final class Fixture: Sendable {
  private let listener: NWListener
  private let queue = DispatchQueue(label: "test.t3")
  private let redirect = Mutex("")
  private let challenge = Mutex("")
  private let stream: Bool
  private let scope: String
  enum Failure: Sendable {
    case nonJSON, partialEnvironment, slowEnvironment, largeEnvironment
    case badInitialize, badTools, pauseFirstHandshake, supportsLookup, unauthorized, gatewayTimeout
    case pauseWrite, pausePreflight, internalError, wrongTokenType, insufficientScope
    case resumeUnavailable, resumeUnauthorized, pauseResume, delayToken, lostToken
    case wrongState, wrongIssuer, redirect, lostReply, expired, missingLaunch, pausedLogin
  }
  private let failure: Failure?
  let calls = Mutex<[String]>([])
  let issued = Mutex(0)
  let revoked = Mutex<[String]>([])
  private let environment: @Sendable () throws -> Object
  let respond: @Sendable (String, Object) throws -> Object

  init(
    write: Bool = false, stream: Bool = false, failure: Failure? = nil,
    respond: @escaping @Sendable (String, Object) throws -> Object = { _, _ in [:] },
    environment: @escaping @Sendable () throws -> Object = {
      ["environmentId": "env", "serverVersion": "1.2.3"]
    }
  ) async throws {
    scope = write ? "orchestration:read orchestration:operate" : "orchestration:read"
    self.stream = stream
    self.failure = failure
    self.environment = environment
    self.respond = respond
    let parameters = NWParameters.tcp
    parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
    listener = try NWListener(using: parameters)
    listener.newConnectionHandler = { [weak self] connection in
      guard let self else { return }
      connection.start(queue: queue)
      receive(connection, Data())
    }
    listener.start(queue: queue)
    for _ in 0..<200 {
      if case .ready = listener.state { return }
      try await Task.sleep(for: .milliseconds(5))
    }
    throw T3Error.unavailable
  }

  deinit { listener.cancel() }

  func waitForCall(_ name: String) async throws {
    for _ in 0..<200 {
      if calls.withLock({ $0.contains(name) }) { return }
      try await Task.sleep(for: .milliseconds(10))
    }
    try #require(calls.withLock { $0.contains(name) })
  }

  var origin: String { "http://127.0.0.1:\(listener.port?.rawValue ?? 0)" }

  func client() throws -> T3MCPClient {
    let url = try #require(URL(string: origin + "/mcp"))
    return try T3MCPClient(endpoint: url) { [self] url in
      let query = parameters(url.query())
      #expect(url.absoluteString.hasPrefix(origin + "/oauth/mcp/authorize?"))
      #expect(query["client_id"] == "public")
      #expect(query["response_type"] == "code")
      #expect(query["code_challenge_method"] == "S256")
      #expect(query["resource"] == origin + "/mcp")
      #expect(query["code_verifier"] == nil)
      challenge.withLock { $0 = query["code_challenge"] ?? "" }
      let registered = redirect.withLock { $0 }
      guard query["redirect_uri"] == registered, registered.hasPrefix("http://127.0.0.1:"),
        var callback = URLComponents(string: registered)
      else { return false }
      callback.queryItems = [
        .init(name: "state", value: query["state"]),
        .init(name: "code", value: "temporary+code"),
        .init(name: "iss", value: failure == .wrongIssuer ? "other" : origin),
      ]
      guard let target = callback.url else { return false }
      if failure == .pausedLogin {
        calls.withLock { $0.append("open") }
        return true
      }
      let forged = URL(string: registered + "?state=wrong&code=forged&iss=" + origin)
      Task {
        let session = URLSession(configuration: .ephemeral)
        if failure == .wrongState, let forged { _ = try? await session.data(from: forged) }
        _ = try? await session.data(from: target)
      }
      return true
    }
  }

  private func receive(_ connection: NWConnection, _ partial: Data) {
    connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) {
      [weak self] data, _, _, _ in
      guard let self, let data else {
        connection.cancel()
        return
      }
      let bytes = partial + data
      guard let split = bytes.range(of: Data("\r\n\r\n".utf8)) else {
        receive(connection, bytes)
        return
      }
      let header = String(decoding: bytes[..<split.lowerBound], as: UTF8.self)
      let length =
        header.components(separatedBy: "\r\n").first {
          $0.lowercased().hasPrefix("content-length:")
        }?.split(separator: " ").last.flatMap { Int($0) } ?? 0
      let body = bytes.suffix(from: split.upperBound)
      guard body.count >= length else {
        receive(connection, bytes)
        return
      }
      do {
        let path = String(header.split(separator: " ")[1])
        guard let response = try reply(path, header, Data(body)) else {
          connection.receive(minimumIncompleteLength: 1, maximumLength: 1) { _, _, _, _ in
            connection.cancel()
          }
          return
        }
        if path == "/oauth/mcp/token" && failure == .delayToken {
          calls.withLock { $0.append("issuing") }
          queue.asyncAfter(deadline: .now() + .milliseconds(300)) {
            connection.send(
              content: response, completion: .contentProcessed { _ in connection.cancel() })
          }
          return
        }
        connection.send(
          content: response, completion: .contentProcessed { _ in connection.cancel() })
      } catch {
        Issue.record(error)
        connection.cancel()
      }
    }
  }

  private func parameters(_ query: String?) -> [String: String] {
    var parts = URLComponents()
    parts.percentEncodedQuery = query
    return Dictionary(
      uniqueKeysWithValues: (parts.queryItems ?? []).map { ($0.name, $0.value ?? "") })
  }

  private func reply(_ path: String, _ header: String, _ body: Data) throws -> Data? {
    if path == "/mcp" { return try mcpReply(header, body) }
    #expect(!header.lowercased().contains("authorization:"))
    if path == "/.well-known/t3/environment" { return try environmentReply(header) }
    return try oauthReply(path, body)
  }

  private func environmentReply(_ header: String) throws -> Data? {
    calls.withLock { $0.append("environment") }
    #expect(header.hasPrefix("GET "))
    #expect(!header.lowercased().contains("cookie:"))
    switch failure {
    case .redirect:
      return Data("HTTP/1.1 302 Found\r\nLocation: /unexpected\r\nContent-Length: 0\r\n\r\n".utf8)
    case .nonJSON: return try response(environment(), type: "text/html")
    case .partialEnvironment: return try response(environment(), status: 206)
    case .slowEnvironment: return nil
    case .largeEnvironment:
      var object = try environment()
      object["padding"] = String(repeating: "x", count: 65_536)
      return try response(object)
    default: return try response(environment())
    }
  }

  private func oauthReply(_ path: String, _ body: Data) throws -> Data? {
    switch path {
    case "/.well-known/oauth-protected-resource/mcp":
      return try response(["resource": origin + "/mcp", "authorization_servers": [origin]])
    case "/.well-known/oauth-authorization-server":
      return try response([
        "issuer": origin, "authorization_endpoint": origin + "/oauth/mcp/authorize",
        "revocation_endpoint": origin + "/oauth/mcp/revoke",
        "token_endpoint": origin + "/oauth/mcp/token",
        "registration_endpoint": origin + "/oauth/mcp/register",
        "code_challenge_methods_supported": ["S256"],
      ])
    case "/oauth/mcp/register":
      let registration = try #require(JSONSerialization.jsonObject(with: body) as? Object)
      let addresses = try #require(registration["redirect_uris"] as? [String])
      #expect(registration["token_endpoint_auth_method"] as? String == "none")
      redirect.withLock { $0 = addresses.first ?? "" }
      return try response(["client_id": "public", "redirect_uris": addresses], status: 201)
    case "/oauth/mcp/token":
      if failure == .wrongIssuer { Issue.record("Unexpected token exchange") }
      let form = parameters(String(decoding: body, as: UTF8.self))
      #expect(form["code"] == "temporary+code")
      #expect(form["redirect_uri"] == redirect.withLock { $0 })
      #expect(form["resource"] == origin + "/mcp")
      let verifier = try #require(form["code_verifier"])
      let digest = Data(SHA256.hash(data: Data(verifier.utf8))).base64EncodedString()
        .replacingOccurrences(of: "=", with: "").replacingOccurrences(of: "/", with: "_")
        .replacingOccurrences(of: "+", with: "-")
      #expect(challenge.withLock { $0 } == digest)
      if failure == .lostToken {
        calls.withLock { $0.append("issuing") }
        return nil
      }
      let number = issued.withLock {
        $0 += 1
        return $0
      }
      return try response([
        "access_token": "fixture-\(number)",
        "token_type": failure == .wrongTokenType ? "Other" : "Bearer",
        "scope": failure == .insufficientScope ? "other" : scope,
      ])
    case "/oauth/mcp/revoke":
      let form = parameters(String(decoding: body, as: UTF8.self))
      let token = try #require(form["token"])
      revoked.withLock { $0.append(token) }
      calls.withLock { $0.append("revoke") }
      return try response(nil)
    default:
      Issue.record("Unexpected route")
      return try response(nil, status: 404)
    }
  }

  private func mcpReply(_ header: String, _ body: Data) throws -> Data? {
    let number = issued.withLock { $0 }
    #expect(header.lowercased().contains("authorization: bearer fixture-\(number)"))
    let rpc = try #require(JSONSerialization.jsonObject(with: body) as? Object)
    let method = try #require(rpc["method"] as? String)
    calls.withLock { $0.append(method) }
    var result: Object
    switch method {
    case "initialize":
      #expect(!header.lowercased().contains("mcp-session-id:"))
      if failure == .badInitialize { return try response(nil, status: 500) }
      if calls.withLock({ $0.filter { $0 == "initialize" }.count }) == 2 {
        switch failure {
        case .resumeUnavailable: return try response(nil, status: 503)
        case .resumeUnauthorized: return try response(nil, status: 401)
        case .pauseResume:
          calls.withLock { $0.append("resuming") }
          return nil
        default: break
        }
      }
      let params = try #require(rpc["params"] as? Object)
      #expect(params["protocolVersion"] as? String == "2025-06-18")
      result = ["protocolVersion": "2025-06-18", "capabilities": ["tools": Object()]]
    case "notifications/initialized": return try response(nil, status: 202)
    case "tools/list":
      if failure == .badTools { return try response(nil, status: 500) }
      if failure == .pauseFirstHandshake && number == 1 { return nil }
      result = [
        "tools": ["project_list", "thread_list", "thread_read", "thread_send", "thread_launch"]
          .filter { failure != .missingLaunch || $0 != "thread_launch" }
          .map { name -> Object in
            var tool: Object = ["name": "t3_" + name]
            if name == "thread_list" && failure == .supportsLookup {
              tool["inputSchema"] = ["properties": ["clientRequestId": ["type": "string"]]]
            }
            return tool
          }
      ]
    default:
      let params = try #require(rpc["params"] as? Object)
      let name = try #require(params["name"] as? String)
      let args = try #require(params["arguments"] as? Object)
      switch failure {
      case .pausePreflight where name == "t3_thread_read":
        calls.withLock { $0.append("preflight") }
        return nil
      case .pauseWrite where name == "t3_thread_send":
        let requestID = try #require(args["clientRequestId"] as? String)
        calls.withLock { $0.append(requestID) }
        return nil
      case .internalError:
        return try response([
          "jsonrpc": "2.0", "id": rpc["id"] ?? NSNull(),
          "error": ["code": -32603, "message": "Synthetic"],
        ])
      case .gatewayTimeout: return try response(nil, status: 504)
      case .unauthorized: return try response(nil, status: 401)
      case .expired, .resumeUnavailable, .resumeUnauthorized, .pauseResume:
        return try response(nil, status: 404)
      case .lostReply: return Data()
      case .redirect:
        let location = "Location: " + origin + "/unexpected"
        return Data(
          ("HTTP/1.1 307 Temporary Redirect\r\n" + location + "\r\nContent-Length: 0\r\n\r\n")
            .utf8)
      default: result = try respond(name, args)
      }
    }
    if method != "initialize" {
      #expect(header.lowercased().contains("mcp-session-id: session"))
      #expect(header.lowercased().contains("mcp-protocol-version: 2025-06-18"))
    }
    let reply: Object = ["jsonrpc": "2.0", "id": rpc["id"] ?? NSNull(), "result": result]
    if stream {
      let json = String(
        decoding: try JSONSerialization.data(withJSONObject: reply), as: UTF8.self)
      let events = ": heartbeat\r\n\r\ndata: {}\r\n\r\nevent: message\r\ndata: \(json)\r\n\r\n"
      let headers =
        "HTTP/1.1 200 OK\r\nContent-Type: text/event-stream\r\n"
        + "Mcp-Session-Id: session\r\nConnection: close\r\n\r\n"
      return Data((headers + events).utf8)
    }
    return try response(reply)
  }

  private func response(_ object: Object?, status: Int = 200, type: String = "application/json")
    throws -> Data
  {
    let body = try object.map { try JSONSerialization.data(withJSONObject: $0) } ?? Data()
    let header =
      "HTTP/1.1 \(status) OK\r\nContent-Type: \(type)\r\nMcp-Session-Id: session\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n"
    return Data(header.utf8) + body
  }
}
