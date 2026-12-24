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
    "jpg": "image/jpeg", "png": "image/png", TimedSource.movie.rawValue: "application/octet-stream",
    TimedSource.song.rawValue: "application/json",
  ]
  private static let maxPixels = 3840
  private static let maxBytes = 200 << 20

  private let directory: URL
  private let prefix: String
  private let place: Place

  init(_ pictures: URL, _ place: Place) {
    self.place = place
    directory = pictures.appending(path: place.rawValue)
    prefix = "/\(place.rawValue)/"
  }

  /// Copy a picture upright and at most in 4K. Screenshots stay free of losses. The same picture always gets the same source.
  private func takePicture(_ path: String) throws -> String {
    guard let data = Self.read(path) else { throw CommandError("Cannot read a picture in " + path) }
    let id = Self.digest(data)
    if let source = known(id) { return source }
    guard let (image, isLossless) = Self.decode(data) else {
      throw CommandError("Cannot read a picture in " + path)
    }
    let type: UTType = Self.isOpaque(image) && !isLossless ? .jpeg : .png
    return try save(image, as: type, id)
  }

  /// The copy of a picture, a movie as a clip or the wave of a song. Only slides show songs.
  func take(_ path: String) throws -> String {
    if MovieClip.isMovie(path) {
      return try takeOnce(path) { file, id in
        let clip = try MovieClip(file)
        return (TimedSource.movie.name(id, seconds: clip.header.seconds), try clip.encoded)
      }
    }
    if place == .slides, SoundWave.isSound(path) {
      return try takeOnce(path) { file, id in
        let wave = try SoundWave(file)
        return (TimedSource.song.name(id, seconds: wave.seconds), try JSONEncoder().encode(wave))
      }
    }
    return try takePicture(path)
  }

  /// The same unchanged file is read only once.
  private func takeOnce(
    _ path: String, read: (_ file: URL, _ id: String) throws -> (name: String, content: Data)
  ) throws -> String {
    let file = URL(filePath: path).resolvingSymlinksInPath()
    guard FileManager.default.fileExists(atPath: file.path) else {
      throw CommandError("Cannot find " + path)
    }
    let values = try file.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
    let version =
      "\(path)|\(values.fileSize ?? 0)|\(values.contentModificationDate ?? .distantPast)"
    let id = Self.digest(Data(version.utf8))
    if let source = known(id) { return source }
    let (name, content) = try read(file, id)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try content.write(to: directory.appending(path: name), options: .atomic)
    return prefix + name
  }

  /// The copy that is already there.
  func known(_ id: String) -> String? {
    let names = try? FileManager.default.contentsOfDirectory(atPath: directory.path)
    return names?.first { $0.hasPrefix(id) }.map { prefix + $0 }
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

  /// Remove everything else.
  func keep(only sources: Set<String>) {
    let files = FileManager.default
    for name in (try? files.contentsOfDirectory(atPath: directory.path)) ?? []
    where !sources.contains(prefix + name) {
      try? files.removeItem(at: directory.appending(path: name))
    }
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
