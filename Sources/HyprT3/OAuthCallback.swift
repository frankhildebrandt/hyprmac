import Darwin
import Foundation

/// Reserve an IPv4 loopback port before registering the exact redirect URI.
final class OAuthCallback: Sendable {
  private let listener: Int32
  private let host: String
  var redirect: String { "http://\(host)/callback" }

  init() throws {
    let fd = socket(AF_INET, SOCK_STREAM, 0)
    guard fd >= 0 else { throw T3Error.unavailable }
    var address = sockaddr_in()
    address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
    address.sin_family = sa_family_t(AF_INET)
    address.sin_addr.s_addr = INADDR_LOOPBACK.bigEndian
    var length = socklen_t(address.sin_len)
    let ready = withUnsafeMutablePointer(to: &address) {
      $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
        bind(fd, $0, length) == 0 && getsockname(fd, $0, &length) == 0
      }
    }
    guard ready, fcntl(fd, F_SETFL, O_NONBLOCK) == 0, listen(fd, 4) == 0 else {
      close(fd)
      throw T3Error.unavailable
    }
    listener = fd
    host = "127.0.0.1:\(UInt16(bigEndian: address.sin_port))"
  }

  deinit { close(listener) }

  func code(state: String, issuer: String) async throws -> String {
    let deadline = ContinuousClock.now + .seconds(180)
    while ContinuousClock.now < deadline {
      try Task.checkCancellation()
      let fd = accept(listener, nil, nil)
      if fd >= 0 {
        defer { close(fd) }
        guard let request = try await headers(fd) else { continue }
        let code = try validate(request, state: state, issuer: issuer)
        var enabled: Int32 = 1
        if setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &enabled, 4) == 0 {
          let reply =
            "HTTP/1.1 200 OK\r\nCache-Control: no-store\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
          _ = reply.withCString { write(fd, $0, reply.utf8.count) }
        }
        return code
      }
      guard errno == EAGAIN || errno == EINTR else { throw T3Error.unavailable }
      try await Task.sleep(for: .milliseconds(50))
    }
    throw T3Error.authorizationFailed
  }

  private func headers(_ fd: Int32) async throws -> String? {
    guard fcntl(fd, F_SETFL, O_NONBLOCK) == 0 else { throw T3Error.unavailable }
    var buffer = [UInt8](repeating: 0, count: 4096)
    var data = Data()
    let deadline = ContinuousClock.now + .seconds(2)
    while data.count < 16384, ContinuousClock.now < deadline {
      let count = Darwin.read(fd, &buffer, buffer.count)
      if count > 0 {
        data.append(contentsOf: buffer.prefix(count))
        if data.range(of: Data("\r\n\r\n".utf8)) != nil {
          return String(data: data, encoding: .utf8)
        }
      } else if count < 0 && errno == EAGAIN {
        try await Task.sleep(for: .milliseconds(20))
      } else {
        return nil
      }
    }
    return nil
  }

  private func validate(_ request: String, state: String, issuer: String) throws -> String {
    let lines = request.components(separatedBy: "\r\n")
    let first = lines[0].split(separator: " ")
    let hosts = lines.map { $0.lowercased() }.filter { $0.hasPrefix("host:") }
    guard first.count == 3, first[0] == "GET", hosts == ["host: " + host],
      first[1].hasPrefix("/callback?"), let url = URLComponents(string: String(first[1])),
      url.fragment == nil, let items = url.queryItems
    else { throw T3Error.authorizationFailed }
    let fields = Dictionary(grouping: items, by: \.name)
    guard fields.values.allSatisfy({ $0.count == 1 }), fields["error"] == nil,
      fields["state"]?.first?.value == state, fields["iss"]?.first?.value == issuer,
      let code = fields["code"]?.first?.value, !code.isEmpty
    else { throw T3Error.authorizationFailed }
    return code
  }
}
