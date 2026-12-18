import Foundation
import HyprT3

package struct BrowserTab: Codable, Equatable, Sendable {
  package enum Content: Equatable, Sendable {
    case web(address: String, title: String)
    case t3(T3ThreadID)
    case protectedT3
  }

  package internal(set) var endpoint: URL?
  let dedicated: Bool
  package let id: UUID
  package internal(set) var content: Content
  package internal(set) var pin: BrowserPin?

  init(content: Content, dedicated: Bool = false, endpoint: URL? = nil) {
    self.endpoint = endpoint
    self.dedicated = dedicated
    id = UUID()
    self.content = content
  }

  package var isWeb: Bool {
    if case .web = content { return true }
    return false
  }

  package var address: String {
    switch content {
    case .web(let address, _): return address
    case .protectedT3: return ""
    case .t3(let id):
      guard let environment = id.environmentID else { return "" }
      return "t3-thread://v2/\(environment)/\(id.threadID)"
    }
  }

  package var title: String {
    switch content {
    case .web(_, let title): title
    case .protectedT3, .t3: "T3 Code"
    }
  }

  /// Keep the original web record format readable by previous versions.
  private enum Key: CodingKey { case id, address, title, pin, t3, dedicated, endpoint }

  package init(from decoder: any Decoder) throws {
    let record = try decoder.container(keyedBy: Key.self)
    endpoint = try record.decodeIfPresent(URL.self, forKey: .endpoint)
    dedicated = try record.decodeIfPresent(Bool.self, forKey: .dedicated) ?? false
    id = try record.decode(UUID.self, forKey: .id)
    pin = try record.decodeIfPresent(BrowserPin.self, forKey: .pin)
    let invalid = DecodingError.dataCorrupted(
      .init(
        codingPath: decoder.codingPath,
        debugDescription: "Ambiguous browser tab content"))
    if record.contains(.t3) {
      guard !record.contains(.address), !record.contains(.title) else { throw invalid }
      content = .t3(try record.decode(T3ThreadID.self, forKey: .t3))
    } else {
      guard endpoint == nil, !dedicated else { throw invalid }
      content = .web(
        address: try record.decode(String.self, forKey: .address),
        title: try record.decode(String.self, forKey: .title))
    }
  }

  package func encode(to encoder: any Encoder) throws {
    var record = encoder.container(keyedBy: Key.self)
    try record.encodeIfPresent(endpoint, forKey: .endpoint)
    if dedicated { try record.encode(true, forKey: .dedicated) }
    try record.encode(id, forKey: .id)
    try record.encodeIfPresent(pin, forKey: .pin)
    switch content {
    case .web(let address, let title):
      try record.encode(address, forKey: .address)
      try record.encode(title, forKey: .title)
    case .protectedT3:
      throw EncodingError.invalidValue(
        id,
        .init(
          codingPath: encoder.codingPath, debugDescription: "A pin projection cannot be persisted"))
    case .t3(let id): try record.encode(id, forKey: .t3)
    }
  }
}
