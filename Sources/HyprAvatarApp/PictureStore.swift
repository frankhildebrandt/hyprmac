import CryptoKit
import Foundation
import HyprAvatarControl
import HyprIPC
import ImageIO
import UniformTypeIdentifiers

/// Keeps an own copy of the shown picture. The original may move or disappear.
struct PictureStore: Sendable {
  /// The folders below the common directory, one for each place that shows a picture.
  enum Place: String, CaseIterable { case photos, slides }

  static let types = [
    "jpg": "image/jpeg", "png": "image/png", MovieSource.type: "application/octet-stream",
  ]
  private static let maxPixels = 3840
  private static let maxBytes = 200 << 20

  private let directory: URL
  private let prefix: String

  init(_ pictures: URL, _ place: Place) {
    directory = pictures.appending(path: place.rawValue)
    prefix = "/\(place.rawValue)/"
  }

  /// Copy a picture upright and at most in 4K. Screenshots stay free of losses. The same picture always gets the same source.
  private func takePicture(_ path: String) throws -> String {
    guard let data = Self.read(path), let (image, isLossless) = Self.decode(data) else {
      throw CommandError("Cannot read a picture in " + path)
    }
    let type: UTType = Self.isOpaque(image) && !isLossless ? .jpeg : .png
    return try save(image, as: type, Self.digest(data))
  }

  /// A picture as it is or a movie as a clip. The same unchanged movie is read only once.
  func take(_ path: String) throws -> String {
    guard MovieClip.isMovie(path) else { return try takePicture(path) }
    let file = URL(filePath: path).resolvingSymlinksInPath()
    guard FileManager.default.fileExists(atPath: file.path) else {
      throw CommandError("Cannot read a movie in " + path)
    }
    let values = try file.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
    let version =
      "\(path)|\(values.fileSize ?? 0)|\(values.contentModificationDate ?? .distantPast)"
    let id = Self.digest(Data(version.utf8))
    let known = try? FileManager.default.contentsOfDirectory(atPath: directory.path)
    if let name = known?.first(where: { $0.hasPrefix(id) }) { return prefix + name }
    let clip = try MovieClip(file)
    let name = MovieSource.name(id, seconds: clip.header.seconds)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try clip.write(to: directory.appending(path: name))
    return prefix + name
  }

  func save(_ image: CGImage, as type: UTType, _ name: String) throws -> String {
    let name = name + (type == .jpeg ? ".jpg" : ".png")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try Self.encode(image, as: type).write(to: directory.appending(path: name), options: .atomic)
    return prefix + name
  }

  static func read(_ path: String) -> Data? {
    let url = URL(filePath: path).resolvingSymlinksInPath()
    let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
    guard values?.isRegularFile == true, (values?.fileSize ?? 0) <= maxBytes else { return nil }
    return try? Data(contentsOf: url)
  }

  static func digest(_ data: Data) -> String {
    SHA256.hash(data: data).prefix(12).map { String(format: "%02x", $0) }.joined()
  }

  func contains(_ source: String) -> Bool {
    let name = source.dropFirst(prefix.count)
    return FileManager.default.fileExists(atPath: directory.appending(path: name).path)
  }

  /// Remove what nobody shows. A fresh clip may still wait for its command.
  func keep(only sources: Set<String>) {
    let files = FileManager.default
    for name in (try? files.contentsOfDirectory(atPath: directory.path)) ?? []
    where !sources.contains(prefix + name) && !isFreshClip(name) {
      try? files.removeItem(at: directory.appending(path: name))
    }
  }

  private func isFreshClip(_ name: String) -> Bool {
    guard name.hasSuffix("." + MovieSource.type) else { return false }
    let file = directory.appending(path: name)
    let made = try? file.resourceValues(forKeys: [.creationDateKey]).creationDate
    return (made ?? .distantPast).timeIntervalSinceNow > -600
  }

  private static func decode(_ data: Data) -> (CGImage, isLossless: Bool)? {
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: maxPixels,
    ]
    guard let source = CGImageSourceCreateWithData(data as CFData, nil),
      let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    else { return nil }
    return (image, CGImageSourceGetType(source) as String? == UTType.png.identifier)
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
