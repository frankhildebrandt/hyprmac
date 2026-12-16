import Foundation

/// A cursor is scoped to one application launch. Never retain titles or frame data.
struct EventLog {
  private var cursor = 0
  private var recent: [Object] = []

  mutating func record(_ name: String, arguments: [String] = []) {
    cursor += 1
    recent.append(["cursor": cursor, "name": name, "arguments": arguments])
    if recent.count > 256 { recent.removeFirst() }
  }

  func since(_ value: String) throws -> Object {
    guard let index = Int(value), index >= 0 else { throw CommandError("Invalid cursor") }
    let reset = index > cursor || index < cursor - recent.count
    let events = reset ? recent : Array(recent.suffix(cursor - index))
    return ["cursor": cursor, "reset": reset, "events": events]
  }
}
