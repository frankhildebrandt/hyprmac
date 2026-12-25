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
    "ttf": "font/ttf", "otf": "font/otf", clip: "application/octet-stream",
  ]
  /// A movie that HyprAvatar has prepared. It may be larger than everything else together.
  private static let clip = "clip"
  /// Files that only HyprAvatar itself or a reader uses.
  private static let documents: Set = ["md", "txt", "wav"]
  private static let maxFiles = 256
  private static let maxBytes = 64 << 20

  let root: URL
  let files: [String]
  let manifest: AddonManifest

  /// Hidden files are left out, and all that a design does not name. Links could lead out of the folder and are refused.
  init(_ url: URL, isBundled: Bool = false) throws {
    root = url.resolvingSymlinksInPath()
    let found = try Self.list(root)
    guard found.contains("addon.json") else {
      throw CommandError("Expected addon.json in " + root.path)
    }
    manifest = try AddonManifest(
      Self.text(of: root.appending(path: "addon.json")), isBundled: isBundled)
    if let missing = manifest.files.first(where: { !found.contains($0) }) {
      throw CommandError("Missing " + missing)
    }
    let named = Set(manifest.files + ["addon.json"])
    files = manifest.kind == .design ? found.filter(named.contains) : found
    if let logo = manifest.design?.logo { try Self.check(logo: root.appending(path: logo)) }
  }

  private static func text(of file: URL) throws -> String {
    do { return try String(contentsOf: file, encoding: .utf8) } catch {
      throw CommandError("Cannot read \(file.path). \(error.localizedDescription)")
    }
  }

  /// WebKit does not hand out a picture on which it has drawn foreign content, so there would be no PDF.
  private static func check(logo: URL) throws {
    guard logo.pathExtension.lowercased() == "svg",
      try Data(contentsOf: logo).range(of: Data("<foreignObject".utf8)) != nil
    else { return }
    throw CommandError(
      "\(logo.lastPathComponent) contains foreignObject. Save the logo as a plain SVG or as a PNG.")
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
      if type != clip { bytes += values.fileSize ?? 0 }
      guard files.count <= maxFiles, bytes <= maxBytes else {
        throw CommandError("An add-on has up to \(maxFiles) files and 64 MiB")
      }
    }
    return files
  }
}
