import Foundation
import HyprIPC
import Synchronization

/// Only freshly read bytes may reuse a previous result. A failed read has no fallback.
final class ToolCatalogCache: Sendable {
  enum Document: Equatable, Sendable {
    case bundle(Data)
    case reply(Data)
  }

  private let entries = Mutex([ToolApp: (Document, [Command])]())

  func read(_ app: ToolApp, _ document: Document, decode: () throws -> [Command]) rethrows
    -> [Command]
  {
    if let (bytes, commands) = entries.withLock({ $0[app] }), bytes == document {
      return commands
    }
    let commands = try decode()
    entries.withLock { $0[app] = (document, commands) }
    return commands
  }
}
