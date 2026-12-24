import Foundation
import HyprIPC

package enum AddonValue: Codable, Equatable, Sendable {
  case number(Double)
  case bool(Bool)
  case text(String)

  /// JSON numbers and booleans both arrive as NSNumber.
  init?(_ value: Any?) {
    if let text = value as? String {
      self = .text(text)
    } else if let number = value as? NSNumber {
      self =
        CFGetTypeID(number) == CFBooleanGetTypeID()
        ? .bool(number.boolValue) : .number(number.doubleValue)
    } else {
      return nil
    }
  }

  package init(from decoder: any Decoder) throws {
    let value = try decoder.singleValueContainer()
    if let bool = try? value.decode(Bool.self) {
      self = .bool(bool)
    } else if let number = try? value.decode(Double.self) {
      self = .number(number)
    } else {
      self = .text(try value.decode(String.self))
    }
  }

  package func encode(to encoder: any Encoder) throws {
    var value = encoder.singleValueContainer()
    switch self {
    case .number(let number): try value.encode(number)
    case .bool(let bool): try value.encode(bool)
    case .text(let text): try value.encode(text)
    }
  }
}

extension FormatStyle where Self == FloatingPointFormatStyle<Double> {
  /// Digits as in JSON, independent of the language of the Mac.
  fileprivate static var plain: Self {
    .number.grouping(.never).locale(Locale(identifier: "en_US_POSIX"))
  }
}

/// One parameter of a prop function, declared with a small part of JSON Schema.
package struct AddonParameter: Equatable, Sendable {
  package enum Kind: String, Sendable { case number, integer, boolean, string }

  static let fields: Set = ["type", "description", "default", "minimum", "maximum", "enum"]
  static let maxText = 500

  package let kind: Kind
  package let minimum: Double
  package internal(set) var maximum: Double
  package let choices: [String]?
  /// Tells an unfamiliar user what the value means.
  package let description: String?
  package let standard: AddonValue

  init(_ name: String, _ fields: Message) throws {
    try Manifest.expect(fields, only: Self.fields, in: name)
    guard let kind = (fields["type"] as? String).flatMap(Kind.init(rawValue:)) else {
      throw CommandError("Parameter \(name) needs the type number, integer, boolean or string")
    }
    guard let standard = AddonValue(fields["default"]) else {
      throw CommandError("Parameter \(name) needs a default")
    }
    self.kind = kind
    description = try Self.optional("description", of: name, fields)
    minimum = try Self.optional("minimum", of: name, fields) ?? -.greatestFiniteMagnitude
    maximum = try Self.optional("maximum", of: name, fields) ?? .greatestFiniteMagnitude
    choices = try Self.optional("enum", of: name, fields)
    self.standard = standard
    guard accepts(standard) else { throw CommandError("The default of \(name) does not fit") }
  }

  private static func optional<Value>(_ field: String, of name: String, _ fields: Message) throws
    -> Value?
  {
    guard let value = fields[field] else { return nil }
    guard let value = value as? Value else {
      throw CommandError("Invalid \(field) of parameter \(name)")
    }
    return value
  }

  /// Completes "Expected field as …" in an error message.
  var expectation: String {
    let limits = [
      minimum > -.greatestFiniteMagnitude ? "from \(minimum.formatted(.plain))" : nil,
      maximum < .greatestFiniteMagnitude ? "to \(maximum.formatted(.plain))" : nil,
    ].compactMap(\.self)
    return switch kind {
    case .number: (["a number"] + limits).joined(separator: " ")
    case .integer: (["an integer"] + limits).joined(separator: " ")
    case .boolean: "true or false"
    case .string: choices?.joined(separator: " or ") ?? "a text of up to \(Self.maxText) bytes"
    }
  }

  func accepts(_ value: AddonValue) -> Bool {
    switch (kind, value) {
    case (.number, .number(let number)): minimum <= number && number <= maximum
    case (.integer, .number(let number)):
      minimum <= number && number <= maximum && number.rounded() == number
    case (.boolean, .bool): true
    case (.string, .text(let text)): choices?.contains(text) ?? (text.utf8.count <= Self.maxText)
    default: false
    }
  }
}
