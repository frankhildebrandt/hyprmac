import Foundation
import HyprIPC

/// JSON that somebody has written by hand into a file. Only its line helps to find a fault there.
enum WrittenJSON {
  static func object(_ text: String, in place: String) throws -> Message {
    do { return try Wire.decode(text) } catch {
      let reason = (error as NSError).userInfo[NSDebugDescriptionErrorKey] as? String
      throw CommandError(
        ["Expected a JSON object in \(place)", reason].compactMap(\.self).joined(separator: ". "))
    }
  }
}
