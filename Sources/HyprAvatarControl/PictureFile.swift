import HyprIPC

/// The path of a picture in a JSON object. The app reads the file and keeps a copy.
enum PictureFile {
  static func take(from fields: inout Message) throws -> String? {
    guard let value = fields.removeValue(forKey: "file") else { return nil }
    guard let file = value as? String, file.hasPrefix("/") else {
      throw CommandError("Expected the absolute path of a picture in file")
    }
    return file
  }

  static let schema: [String: String] = [
    "type": "string", "pattern": "^/",
    "description": "Absolute path of a picture or movie on this Mac. A movie plays without sound.",
  ]
}
