import AppKit
import HyprAvatarControl
import HyprIPC
import Testing
import UniformTypeIdentifiers

@testable import HyprAvatarApp

/// A picture whose left half is red and whose right half is blue.
func redAndBlue(width: Int = 160, height: Int = 100, opaque: Bool = true) throws -> CGImage {
  let alpha: CGImageAlphaInfo = opaque ? .noneSkipLast : .premultipliedLast
  let context = try #require(
    CGContext(
      data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: alpha.rawValue))
  context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
  context.fill(CGRect(x: 0, y: 0, width: width / 2, height: height))
  context.setFillColor(red: 0, green: 0, blue: 1, alpha: 1)
  context.fill(CGRect(x: width / 2, y: 0, width: width - width / 2, height: height))
  return try #require(context.makeImage())
}

/// Write a picture as a file of the given type. The orientation follows the EXIF numbers.
func save(_ image: CGImage, to url: URL, as type: UTType = .png, orientation: Int = 1) throws {
  try FileManager.default.createDirectory(
    at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
  let target = try #require(
    CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil))
  CGImageDestinationAddImage(
    target, image, [kCGImagePropertyOrientation: orientation] as CFDictionary)
  try #require(CGImageDestinationFinalize(target))
}

@MainActor private struct Album {
  let fixture: RuntimeFixture

  init() throws {
    fixture = try RuntimeFixture()
    try fixture.runtime.start()
  }

  var photo: Photo? { fixture.shown.last?.photo }

  func url(_ name: String) -> URL { fixture.environment.root.appending(path: "work/" + name) }

  func set(_ name: String, _ more: Message = [:]) throws {
    let fields = more.merging(["file": url(name).path]) { $1 }
    try fixture.runtime.execute(["avatar.photo.set", Wire.encode(fields)])
  }

  func copies() throws -> [String] {
    try FileManager.default.contentsOfDirectory(
      atPath: fixture.environment.root.appending(path: "photos").path)
  }

  /// Width and height of the copy that the stage shows.
  func size() throws -> [Int] {
    let name = try #require(photo).source.split(separator: "/").last.map(String.init)
    let file = fixture.environment.root.appending(path: "photos").appending(
      path: try #require(name))
    let copy = try #require(NSBitmapImageRep(data: Data(contentsOf: file)))
    return [copy.pixelsWide, copy.pixelsHigh]
  }
}

@MainActor @Test func aPhotoStaysAfterALightChangeARestartAndTheEndOfTheOriginal() throws {
  let album = try Album()
  defer { album.fixture.close() }
  try save(redAndBlue(), to: album.url("bay.png"))
  try album.set("bay.png", ["x": 0.2])
  try album.fixture.runtime.execute(["avatar.light", "night"])
  let photo = try #require(album.photo)
  #expect(photo.x == 0.2 && photo.y == 0.5 && photo.zoom == 1)
  try FileManager.default.removeItem(at: album.url("bay.png"))
  album.fixture.restart()
  try album.fixture.runtime.start()
  #expect(album.photo == photo)
  #expect(try album.size() == [160, 100])
}

@MainActor @Test func aCropBelongsToItsPhotoAndOnlyTheShownCopyIsKept() throws {
  let album = try Album()
  defer { album.fixture.close() }
  try save(redAndBlue(), to: album.url("bay.png"))
  try save(redAndBlue(width: 90), to: album.url("hill.png"))
  try album.set("bay.png", ["zoom": 2])
  let bay = try #require(album.photo)
  try album.fixture.runtime.execute(["avatar.photo.set", #"{"y":0.1}"#])
  #expect(album.photo?.source == bay.source && album.photo?.zoom == 2 && album.photo?.y == 0.1)
  try album.set("bay.png")
  #expect(album.photo?.source == bay.source && album.photo?.zoom == 2)
  try album.set("hill.png")
  #expect(album.photo?.source != bay.source && album.photo?.zoom == 1 && album.photo?.y == 0.5)
  #expect(try album.copies().count == 1)
  try album.fixture.runtime.execute(["avatar.photo.remove"])
  #expect(album.photo == nil)
  #expect(try album.copies().isEmpty)
}

@MainActor @Test func photosFromACameraAreTurnedUprightAndReduced() throws {
  let album = try Album()
  defer { album.fixture.close() }
  try save(redAndBlue(), to: album.url("phone.heic"), as: .heic, orientation: 6)
  try album.set("phone.heic")
  #expect(try album.size() == [100, 160])
  try save(redAndBlue(width: 5000, height: 2500), to: album.url("wide.jpg"), as: .jpeg)
  try album.set("wide.jpg")
  #expect(try album.size() == [3840, 1920])
}

@MainActor @Test func anythingButAPictureIsRefusedAndKeepsTheScene() throws {
  let album = try Album()
  defer { album.fixture.close() }
  #expect(throws: CommandError.self) {
    try album.fixture.runtime.execute(["avatar.photo.set", #"{"zoom":2}"#])
  }
  try save(redAndBlue(), to: album.url("bay.png"))
  try album.set("bay.png")
  let before = album.photo
  try "no picture".write(to: album.url("note.png"), atomically: true, encoding: .utf8)
  for name in ["note.png", "missing.png", ""] {
    #expect(throws: CommandError.self) { try album.set(name) }
  }
  #expect(album.photo == before)
  #expect(try album.copies().count == 1)
}

@MainActor @Test func aSceneWithoutItsPhotoStillStarts() throws {
  let album = try Album()
  defer { album.fixture.close() }
  try save(redAndBlue(), to: album.url("bay.png"))
  try album.set("bay.png")
  try album.fixture.runtime.execute(["avatar.light", "stage"])
  album.fixture.restart()
  try FileManager.default.removeItem(
    at: album.fixture.environment.root.appending(path: "photos"))
  try album.fixture.runtime.start()
  #expect(album.photo == nil && album.fixture.shown.last?.light == "stage")
}

@MainActor @Test func aPreparedPictureWaitsForItsCommandAndIsReadOnlyOnce() throws {
  let album = try Album()
  defer { album.fixture.close() }
  let files = FileDesk(album.fixture.environment)
  let file = album.url("bay.png")
  try save(redAndBlue(), to: file)
  let args = ["avatar.photo.set", #"{"file":"\#(file.path)"}"#]
  #expect(try files.prepare(args) == args)
  files.photos.keep(only: [])
  #expect(try album.copies().count == 1)
  try FileManager.default.removeItem(at: file)
  let source = try files.photos.take(file.path)
  #expect(files.photos.store.contains(source))
  files.photos.keep(only: [])
  #expect(try album.copies().isEmpty)
}

@MainActor @Test func aShortcutOpensAPhotoWithoutHoldingUpTheStage() async throws {
  let album = try Album()
  defer { album.fixture.close() }
  try save(redAndBlue(), to: album.url("bay.png"))
  album.fixture.runtime.run(["avatar.photo.set", #"{"file":"\#(album.url("bay.png").path)"}"#])
  #expect(album.photo == nil)
  #expect(await eventually { album.photo != nil })
}
