/// The path of a picture in a JSON object. The app reads the file and keeps a copy.
enum PictureFile {
  static let schema: [String: String] = [
    "type": "string", "pattern": "^/",
    "description": "Absolute path of a picture or movie on this Mac. A movie plays without sound.",
  ]
}
