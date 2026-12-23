import CryptoKit
import Foundation
import HyprAvatarControl
import HyprIPC
import ImageIO
import UniformTypeIdentifiers

/// Keeps an own copy of the shown photo. The original may move or disappear.
struct PhotoStore {
  static let types = ["jpg": "image/jpeg", "png": "image/png"]
  private static let maxPixels = 3840
  private static let maxBytes = 200 << 20
  private static let prefix = "/photos/"

  let directory: URL

  /// Copy a picture upright and at most in 4K. The same picture always gets the same source.
  func take(_ path: String) throws -> String {
    let url = URL(filePath: path).resolvingSymlinksInPath()
    let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
    guard values?.isRegularFile == true, (values?.fileSize ?? 0) <= Self.maxBytes,
      let data = try? Data(contentsOf: url), let image = Self.decode(data)
    else { throw CommandError("Cannot read a picture in " + path) }
    let type: UTType = Self.isOpaque(image) ? .jpeg : .png
    let digest = SHA256.hash(data: data).prefix(12).map { String(format: "%02x", $0) }.joined()
    let name = digest + (type == .jpeg ? ".jpg" : ".png")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try Self.encode(image, as: type).write(to: directory.appending(path: name), options: .atomic)
    return Self.prefix + name
  }

  func contains(_ photo: Photo) -> Bool {
    let name = photo.source.dropFirst(Self.prefix.count)
    return FileManager.default.fileExists(atPath: directory.appending(path: name).path)
  }

  func keep(only photo: Photo?) {
    let files = FileManager.default
    for name in (try? files.contentsOfDirectory(atPath: directory.path)) ?? []
    where Self.prefix + name != photo?.source {
      try? files.removeItem(at: directory.appending(path: name))
    }
  }

  private static func decode(_ data: Data) -> CGImage? {
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: maxPixels,
    ]
    return CGImageSourceCreateWithData(data as CFData, nil).flatMap {
      CGImageSourceCreateThumbnailAtIndex($0, 0, options as CFDictionary)
    }
  }

  private static func isOpaque(_ image: CGImage) -> Bool {
    [.none, .noneSkipFirst, .noneSkipLast].contains(image.alphaInfo)
  }

  private static func encode(_ image: CGImage, as type: UTType) throws -> Data {
    let data = NSMutableData()
    let options = [kCGImageDestinationLossyCompressionQuality: 0.92] as CFDictionary
    guard
      let target = CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil)
    else { throw CommandError("Cannot save the picture") }
    CGImageDestinationAddImage(target, image, options)
    guard CGImageDestinationFinalize(target) else { throw CommandError("Cannot save the picture") }
    return data as Data
  }
}
