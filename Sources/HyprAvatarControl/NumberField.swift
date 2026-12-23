import Foundation
import HyprIPC

/// One table supplies the limits for validation, for the MCP schema and for error messages.
struct NumberField<Root>: @unchecked Sendable {
  let name: String
  let path: WritableKeyPath<Root, Double>
  let range: ClosedRange<Double>

  init(_ name: String, _ path: WritableKeyPath<Root, Double>, _ range: ClosedRange<Double>) {
    self.name = name
    self.path = path
    self.range = range
  }

  var schema: Message {
    ["type": "number", "minimum": range.lowerBound, "maximum": range.upperBound]
  }

  func write(_ value: Any, to root: inout Root) throws {
    guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
      range.contains(number.doubleValue)
    else { throw CommandError("Expected \(name) from \(range.lowerBound) to \(range.upperBound)") }
    root[keyPath: path] = number.doubleValue
  }
}

extension Array {
  /// Write named numbers. A name outside the table is an error.
  func write<Root>(_ values: Message, to root: inout Root, owner: String) throws
  where Element == NumberField<Root> {
    for (name, value) in values {
      guard let field = first(where: { $0.name == name }) else {
        throw CommandError("Unknown \(owner) field \(name)")
      }
      try field.write(value, to: &root)
    }
  }
}

/// The part of the endless white floor that the figure and the lights can use.
enum Floor {
  static let x = -5.8...5.8
  static let y = 0.0...8.0
  static let z = -15.0...27.0
}

extension Room {
  static let numbers = [
    NumberField("ambient", \Room.ambient, 0...1.5),
    NumberField("duration", \Room.duration, 0...5),
  ]
}

extension Photo {
  static let numbers = [
    NumberField("x", \Photo.x, 0...1), NumberField("y", \Photo.y, 0...1),
    NumberField("zoom", \Photo.zoom, 1...4), NumberField("duration", \Photo.duration, 0...5),
  ]
}

extension Display {
  static let numbers = [NumberField("zoom", \Display.zoom, 1...6)]
}

extension Display.Point {
  static let numbers = [
    NumberField("x", \Display.Point.x, 0...1), NumberField("y", \Display.Point.y, 0...1),
    NumberField("width", \Display.Point.width, 0...1),
    NumberField("height", \Display.Point.height, 0...1),
  ]
}

extension Prop {
  static let numbers = [
    NumberField("x", \Prop.x, Floor.x), NumberField("y", \Prop.y, Floor.y),
    NumberField("z", \Prop.z, Floor.z), NumberField("yaw", \Prop.yaw, -360...360),
    NumberField("scale", \Prop.scale, 0.05...20),
  ]
}

extension Spot {
  static let numbers = [
    NumberField("x", \Spot.x, Floor.x), NumberField("y", \Spot.y, Floor.y),
    NumberField("z", \Spot.z, Floor.z), NumberField("targetX", \Spot.targetX, Floor.x),
    NumberField("targetY", \Spot.targetY, Floor.y), NumberField("targetZ", \Spot.targetZ, Floor.z),
    NumberField("intensity", \Spot.intensity, 0...1), NumberField("angle", \Spot.angle, 12...80),
    NumberField("beam", \Spot.beam, 0...1),
  ]
}
