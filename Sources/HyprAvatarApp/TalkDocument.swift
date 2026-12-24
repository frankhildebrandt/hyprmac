import Foundation
import HyprAvatarControl
import HyprIPC

extension TalkFile {
  /// Read the talk that a command wants to open or film. Every other command stays as it is.
  static func expanded(_ args: [String]) throws -> [String] {
    guard args.count == 2 else { return args }
    switch AvatarCommand(rawValue: args[0]) {
    case .openDeck: return [args[0], try expanded(args[1], read: read)]
    case .exportFilm: return [args[0], try film(args[1])]
    default: return args
    }
  }

  private static func film(_ json: String) throws -> String {
    guard var fields = try? Wire.decode(json), let deck = fields["deck"] as? Message else {
      return json
    }
    fields["deck"] = try Wire.decode(expanded(Wire.encode(deck), read: read))
    return try Wire.encode(fields)
  }

  private static func read(_ path: String) throws -> String {
    do { return try String(contentsOfFile: path, encoding: .utf8) } catch {
      throw CommandError("Cannot read the talk \(path). \(error.localizedDescription)")
    }
  }
}
