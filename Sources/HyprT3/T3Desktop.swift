import Foundation

public struct T3Desktop: Equatable, Sendable {
  public let origin: URL
  public let environmentID: String
  private let pid: pid_t
  public var endpoint: URL { origin.appending(path: "mcp") }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.pid == rhs.pid && lhs.origin == rhs.origin
      && lhs.environmentID.utf8.elementsEqual(rhs.environmentID.utf8)
  }

  package static func isLocalEndpoint(_ value: String) -> Bool {
    value.hasSuffix("/mcp") && loopback(String(value.dropLast(4))) != nil
  }

  package init?(origin: String, environmentID: String, pid: pid_t) {
    guard let url = Self.loopback(origin),
      Self.isIdentifier(environmentID), environmentID != ".", environmentID != "..",
      !environmentID.contains(where: { "/\\?#".contains($0) })
    else { return nil }
    self.origin = url
    self.environmentID = environmentID
    self.pid = pid
  }

  private static func isIdentifier(_ text: String) -> Bool {
    (1...256).contains(text.utf8.count)
      && text.rangeOfCharacter(from: .controlCharacters.union(.whitespacesAndNewlines)) == nil
  }

  private static func loopback(_ value: String) -> URL? {
    guard value.wholeMatch(of: #/http://(?:127\.0\.0\.1|\[::1\]):[1-9][0-9]{0,4}/#) != nil,
      let url = URL(string: value), let port = url.port, port <= 65535
    else { return nil }
    return url
  }

  private struct Runtime: Decodable, Equatable {
    let origin: String
    let pid: pid_t

    static func read(from file: URL) -> Self? {
      guard file.isFileURL else { return nil }
      let fd = open(file.path, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK)
      guard fd >= 0 else { return nil }
      let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
      var info = stat()
      guard fstat(fd, &info) == 0, info.st_uid == getuid(),
        info.st_mode & S_IFMT == S_IFREG, info.st_mode & 0o022 == 0,
        (1...16_384).contains(info.st_size),
        let data = try? handle.read(upToCount: Int(info.st_size) + 1), data.count == info.st_size,
        let runtime = try? JSONDecoder().decode(Self.self, from: data),
        runtime.pid > 0, kill(runtime.pid, 0) == 0
      else { return nil }
      return runtime
    }
  }

  private struct Environment: Decodable {
    let environmentId: String
    let serverVersion: String
  }

  /// A restart during the unauthenticated probe invalidates the entire result.
  @concurrent public static func discover(runtimeFile: URL) async -> Self? {
    guard let runtime = Runtime.read(from: runtimeFile),
      let origin = loopback(runtime.origin)
    else { return nil }
    let http = HTTP(resourceTimeout: 1, bypassProxy: true)
    defer { http.cancel() }
    let request = URLRequest(url: origin.appending(path: ".well-known/t3/environment"))
    guard let (body, response) = try? await http.request(request, limit: 65_536),
      response.statusCode == 200, response.mimeType == "application/json",
      let environment = try? JSONDecoder().decode(Environment.self, from: body),
      isIdentifier(environment.serverVersion),
      Runtime.read(from: runtimeFile) == runtime
    else { return nil }
    return Self(origin: runtime.origin, environmentID: environment.environmentId, pid: runtime.pid)
  }
}
