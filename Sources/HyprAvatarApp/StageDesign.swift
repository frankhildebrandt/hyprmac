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
  fileprivate static func message(_ value: some Encodable) throws -> Message {
    try decode(String(decoding: JSONEncoder().encode(value), as: UTF8.self))
  }
}

extension FilmTalk {
  /// A slide for a document, in the design that the stage has at that time.
  struct Page {
    let slide: Display
    let design: Design?
  }

  /// The commands of the slides may change the design on the way.
  var pages: [Page] {
    var stage = stage
    let designs = deck.slides.map { slide in
      _ = stage.direct(slide.commands ?? [], lights: lights, addons: addons)
      return stage.design?.look
    }
    return deck.pages.map { Page(slide: $0.display, design: designs[$0.index]) }
  }
}
