import Foundation
import HyprAvatarControl
import HyprIPC

/// The design that all cards wear, with the addresses of its files.
package struct StageDesign: Codable, Equatable, Sendable {
  /// The ID of the usual look, which needs no add-on.
  static let usual = "hologram"

  let addon: String
  let look: Design

  init?(_ addon: Addon) {
    guard let design = addon.manifest.design else { return nil }
    self.addon = addon.manifest.id
    look = design.located(addon.address)
  }
}

extension Display {
  /// The slide as the page receives it.
  func message(in design: Design?) throws -> Message {
    var message = try Wire.message(self)
    message["design"] = try design.map(Wire.message)
    return message
  }
}

extension Wire {
  static func message(_ value: some Encodable) throws -> Message {
    try decode(String(decoding: JSONEncoder().encode(value), as: UTF8.self))
  }
}
