import Foundation
import HyprAvatarControl
import HyprIPC

/// A checked folder with addon.json and every file that the add-on needs.
struct AddonFolder {
  /// Files that the page may load, with their content types.
  static let served = [
    "js": "text/javascript", "mjs": "text/javascript", "json": "application/json",
    "glb": "model/gltf-binary", "png": "image/png", "jpg": "image/jpeg", "jpeg": "image/jpeg",
    "webp": "image/webp", "svg": "image/svg+xml", "woff2": "font/woff2", "woff": "font/woff",
    "ttf": "font/ttf", "otf": "font/otf",
  ]
  private static let documents: Set = ["md", "txt"]
  private static let maxFiles = 256
  private static let maxBytes = 64 << 20

  let root: URL
  let files: [String]
  let manifest: AddonManifest

  /// Hidden files are left out. Links could lead out of the folder and are refused.
  init(_ url: URL) throws {
    root = url.resolvingSymlinksInPath()
    files = try Self.list(root)
    guard files.contains("addon.json"),
      let json = try? String(contentsOf: root.appending(path: "addon.json"), encoding: .utf8)
    else { throw CommandError("Expected a readable addon.json in " + root.path) }
    manifest = try AddonManifest(json)
    if let missing = manifest.files.first(where: { !files.contains($0) }) {
      throw CommandError("Missing " + missing)
    }
  }

  func copy(to target: URL) throws {
    for file in files {
      let destination = target.appending(path: file)
      try FileManager.default.createDirectory(
        at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
      try FileManager.default.copyItem(at: root.appending(path: file), to: destination)
    }
  }

  private static func list(_ root: URL) throws -> [String] {
    let keys: Set<URLResourceKey> = [.isRegularFileKey, .isDirectoryKey, .fileSizeKey]
    guard
      let entries = FileManager.default.enumerator(
        at: root, includingPropertiesForKeys: Array(keys),
        options: [.skipsHiddenFiles, .producesRelativePathURLs])
    else { throw CommandError("Cannot read " + root.path) }
    var files: [String] = []
    var bytes = 0
    for case let url as URL in entries {
      let values = try url.resourceValues(forKeys: keys)
      if values.isDirectory == true { continue }
      let name = url.relativePath
      let type = url.pathExtension.lowercased()
      guard values.isRegularFile == true, served[type] != nil || documents.contains(type) else {
        throw CommandError("An add-on cannot contain " + name)
      }
      files.append(name)
      bytes += values.fileSize ?? 0
      guard files.count <= maxFiles, bytes <= maxBytes else {
        throw CommandError("An add-on has up to \(maxFiles) files and 64 MiB")
      }
    }
    return files
  }
}
