import Foundation
import Native

public final class Client {
  private let channel: Channel
  public let terminal: Terminal

  init(path: String) throws {
    channel = try Channel(session_socket(path, false))
    terminal = try Terminal(snapshot: channel.receive())
  }

  public func send(_ key: UInt8) throws {
    try writeAll(Data([key]), to: channel.fd)
  }

  public func resize() throws { try send(0) }

  @discardableResult
  func receive() throws -> Data {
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

func watch(path: String) throws {
  let client = try Client(path: path)
  try client.awaitText("120x40 READY")
  let report = try client.terminal.text()
  guard report.hasPrefix("pid="), let pid = report.dropFirst(4).split(separator: " ").first else {
    throw Failure.invalid
  }
  try client.send(UInt8(ascii: "a"))
  try client.awaitText("BEFORE")
  try writeAll(Data(pid.utf8), to: STDOUT_FILENO)
  close(STDOUT_FILENO)
  while true { try client.receive() }
}
