import CoreGraphics
import Foundation

@testable import HyprMacKit

extension Settings {
  static func load(_ source: String) throws -> Settings {
    let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: file) }
    try source.write(to: file, atomically: true, encoding: .utf8)
    return try read(file)
  }
}

extension Desktop {
  mutating func add(_ id: String, on display: String) {
    discover(id, on: display, bundle: "", title: "", frame: .zero, rules: [])
  }

  /// One display with a tile for each window.
  static func tiled(_ ids: [String] = ["one", "two", "three"], width: CGFloat = 1400) -> Desktop {
    var desktop = Desktop()
    desktop.connect(["main": CGRect(x: 0, y: 30, width: width, height: 1000)])
    for id in ids { desktop.add(id, on: "main") }
    return desktop
  }
}
