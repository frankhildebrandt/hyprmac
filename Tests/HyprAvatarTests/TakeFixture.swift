import CoreGraphics
import CoreVideo
import Foundation
import HyprIPC

@testable import HyprAvatarApp

/// A mask that finds a person in this part of every picture, in shares from the upper left corner.
func person(in area: CGRect) -> PersonMask {
  { picture in
    let (width, height) = (CVPixelBufferGetWidth(picture), CVPixelBufferGetHeight(picture))
    var mask: CVPixelBuffer?
    let surface = [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary
    CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_OneComponent8, surface, &mask)
    guard let mask else { return nil }
    CVPixelBufferLockBaseAddress(mask, [])
    defer { CVPixelBufferUnlockBaseAddress(mask, []) }
    let stride = CVPixelBufferGetBytesPerRow(mask)
    let bytes = CVPixelBufferGetBaseAddress(mask)?.assumingMemoryBound(to: UInt8.self)
    for y in 0..<height {
      for x in 0..<width {
        let point = CGPoint(
          x: (Double(x) + 0.5) / Double(width), y: (Double(y) + 0.5) / Double(height))
        bytes?[y * stride + x] = area.contains(point) ? 255 : 0
      }
    }
    return mask
  }
}

/// Somebody at a table whose lower half is not in the picture.
let bust = CGRect(x: 0.25, y: 0.25, width: 0.25, height: 0.75)

extension RuntimeFixture {
  var take: Message? { try? runtime.execute(["avatar.status"])["take"] as? Message }

  /// Import a recording and wait until it is ready or has failed.
  func importTake(_ fields: Message) async throws -> Message {
    let reply = try runtime.execute(["avatar.take.import", Wire.encode(fields)])
    _ = await eventually { take?["state"] as? String != "running" }
    return reply
  }

  /// Put a file into the work folder and return its path.
  func file(_ name: String, _ content: Data) throws -> String {
    let file = environment.root.appending(path: "work/" + name)
    try FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try content.write(to: file)
    return file.path
  }
}
