import Foundation
import Network
import Synchronization
import Testing

@testable import HyprAvatarApp

/// A server on this Mac that sends everybody to another address and writes down who follows.
private final class Detour: Sendable {
  private let listener: NWListener
  private let queue = DispatchQueue(label: "test.detour")
  let requests = Mutex<[String]>([])

  init() async throws {
    let parameters = NWParameters.tcp
    parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
    listener = try NWListener(using: parameters)
    listener.newConnectionHandler = { [weak self] in self?.answer($0) }
    listener.start(queue: queue)
    for _ in 0..<1000 where listener.state != .ready {
      try await Task.sleep(for: .milliseconds(5))
    }
    try #require(listener.state == .ready, "\(listener.state)")
  }

  deinit { listener.cancel() }

  var address: String { "http://127.0.0.1:\(listener.port?.rawValue ?? 0)" }

  private func answer(_ connection: NWConnection) {
    connection.start(queue: queue)
    connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { data, _, _, _ in
      let request = String(decoding: data ?? Data(), as: UTF8.self)
      self.requests.withLock { $0.append(request) }
      let isFirst = request.hasPrefix("GET /first")
      let head =
        isFirst
        ? "307 Temporary Redirect\r\nLocation: \(self.address)/other\r\nSet-Cookie: a=b; Path=/"
        : "200 OK"
      let reply = "HTTP/1.1 \(head)\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
      connection.send(
        content: Data(reply.utf8), completion: .contentProcessed { _ in connection.cancel() })
    }
  }
}

/// The key for the voice belongs to nobody but the service itself.
@Test func aRedirectDoesNotGetTheKeyAndNoCookieStays() async throws {
  let detour = try await Detour()
  var request = URLRequest(url: try #require(URL(string: detour.address + "/first")))
  request.setValue("secret", forHTTPHeaderField: "X-Goog-Api-Key")
  for _ in 0..<2 {
    let ready = request
    let status = try await Task.detached { try Connection.send(ready).1 }.value
    #expect(status == 307)
  }
  let requests = detour.requests.withLock(\.self)
  #expect(requests.count == 2 && requests.allSatisfy { $0.hasPrefix("GET /first") })
  #expect(!requests.contains { $0.contains("Cookie: a=b") })
}
