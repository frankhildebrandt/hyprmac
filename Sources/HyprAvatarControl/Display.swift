import Foundation
import HyprIPC

/// The slide on the glass display beside the figure. The figure points at the detail.
package struct Display: Codable, Equatable, Sendable {
  package enum Side: String, CaseIterable, Codable, Sendable { case left, right }
  package enum Transition: String, CaseIterable, Codable, Sendable {
    case dissolve, wipe, slide, cut
  }

  /// The middle of a detail and its size, as shares of the whole slide from the top left.
  package struct Point: Codable, Equatable, Sendable {
    package var x = 0.5
    package var y = 0.5
    /// Without a size the detail gets a round outline.
    package var width = 0.0
    package var height = 0.0
    package init() {}
  }

  /// The address of the copy that belongs to HyprAvatar.
  package let source: String
  package var side: Side
  package var zoom = 1.0
  package var point: Point?
  /// How this slide replaced the previous one.
  package var transition: Transition?

  package init(source: String, side: Side) { (self.source, self.side) = (source, side) }
}

/// Another slide, another detail of the shown one, or both.
package struct DisplayPatch {
  package let file: String?
  private let side: Display.Side?
  private let transition: Display.Transition?
  private let point: Display.Point?
  private let changesPoint: Bool
  private let numbers: Message

  package init(_ json: String) throws {
    var fields = try AddonFunction.decode(json)
    guard !fields.isEmpty else { throw CommandError("Expected a file or a change to the display") }
    file = try PictureFile.take(from: &fields)
    side = try Self.choice("side", from: &fields)
    transition = try Self.choice("transition", from: &fields)
    changesPoint = fields["point"] != nil
    point = try fields.removeValue(forKey: "point").flatMap(Self.point)
    numbers = fields
    _ = try applied(to: nil, source: "", side: .right)
  }

  /// A different slide starts without a detail. The side stays until it is named again.
  package func applied(
    to display: Display?, source: String?, side usual: Display.Side
  ) throws -> Display {
    guard let source = source ?? display?.source else {
      throw CommandError("The display shows nothing yet. Name a picture in file.")
    }
    var next = Display(source: source, side: display?.side ?? usual)
    if let display, display.source == source { next = display }
    next.side = side ?? next.side
    next.transition = transition
    if changesPoint { next.point = point }
    try Display.numbers.write(numbers, to: &next, owner: "display")
    return next
  }

  private static func choice<Value: RawRepresentable & CaseIterable>(
    _ name: String, from fields: inout Message
  ) throws -> Value? where Value.RawValue == String {
    guard let value = fields.removeValue(forKey: name) else { return nil }
    guard let choice = (value as? String).flatMap(Value.init(rawValue:)) else {
      let known = Value.allCases.map(\.rawValue).joined(separator: ", ")
      throw CommandError("Expected \(name) as one of \(known)")
    }
    return choice
  }

  /// null takes the detail away.
  private static func point(_ value: Any) throws -> Display.Point? {
    if value is NSNull { return nil }
    guard let fields = value as? Message, fields["x"] != nil, fields["y"] != nil,
      (fields["width"] == nil) == (fields["height"] == nil)
    else { throw CommandError("Expected point with x and y, or also with width and height") }
    var point = Display.Point()
    try Display.Point.numbers.write(fields, to: &point, owner: "point")
    return point
  }
}

/// The path of a picture in a JSON object. The app reads the file and keeps a copy.
enum PictureFile {
  static func take(from fields: inout Message) throws -> String? {
    guard let value = fields.removeValue(forKey: "file") else { return nil }
    guard let file = value as? String, file.hasPrefix("/") else {
      throw CommandError("Expected the absolute path of a picture in file")
    }
    return file
  }

  static let schema: [String: String] = [
    "type": "string", "pattern": "^/",
    "description": "Absolute path of a picture on this Mac, such as JPEG, PNG or HEIC.",
  ]
}
