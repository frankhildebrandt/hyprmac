import Foundation
import HyprAvatarControl
import HyprIPC

extension TalkFile {
  /// Read the talk that a command wants to open. Every other command stays as it is.
  static func expanded(_ args: [String]) throws -> [String] {
    guard args.count == 2, args[0] == AvatarCommand.openDeck.rawValue else { return args }
    return [args[0], try expanded(args[1], read: read)]
  }

  private static func read(_ path: String) throws -> String {
    guard let text = try? String(contentsOfFile: path, encoding: .utf8) else {
      throw CommandError("Cannot read the talk " + path)
    }
    return text
  }
}
