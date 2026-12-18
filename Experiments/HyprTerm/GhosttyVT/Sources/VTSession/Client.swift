import Foundation
import Native

public final class Client {
  private let channel: Channel
  public let terminal: Terminal

  public init(path: String) throws {
    channel = try Channel(session_socket(path, false))
    terminal = try Terminal(snapshot: channel.receive())
  }

  public func send(_ key: UInt8) throws {
    try writeAll(Data([key]), to: channel.fd)
  }

  public func resize() throws { try send(0) }

  @discardableResult
  public func receive() throws -> Data {
    let bytes = try channel.receive()
    if bytes.isEmpty { try terminal.resize() } else { terminal.write(bytes) }
    return bytes
  }

  public func awaitText(_ marker: String) throws {
    let deadline = ContinuousClock.now + .seconds(5)
    while try !terminal.text().contains(marker) {
      guard ContinuousClock.now < deadline else { throw Failure.closed }
      try receive()
    }
  }
}
