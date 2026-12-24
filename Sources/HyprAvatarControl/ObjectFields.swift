import HyprIPC

/// Reads the fields of one JSON object and names the first fault.
struct ObjectFields {
  /// The fields that nobody has read yet.
  private(set) var rest: Message
  /// Everything that somebody has asked for, so that a wrong name can be answered with the right ones.
  private var known: [String] = []
  private let owner: String

  init(_ value: Any, in owner: String) throws {
    guard let fields = value as? Message else {
      throw CommandError("Expected \(owner) as an object")
    }
    rest = fields
    self.owner = owner
  }

  mutating func take(_ name: String) -> Any? {
    known.append(name)
    return rest.removeValue(forKey: name)
  }

  mutating func text(_ name: String, limit: Int) throws -> String? {
    guard let value = take(name) else { return nil }
    guard let text = value as? String, 1...limit ~= text.count else {
      throw CommandError("Expected \(name) of \(owner) as a text of 1 to \(limit) characters")
    }
    return text
  }

  mutating func required(_ name: String, limit: Int) throws -> String {
    guard let text = try text(name, limit: limit) else {
      throw CommandError("Expected \(name) of \(owner)")
    }
    return text
  }

  mutating func number(_ name: String) throws -> Double {
    guard case .number(let number)? = AddonValue(take(name)), abs(number) < 1e15 else {
      throw CommandError("Expected \(name) of \(owner) as a number")
    }
    return number
  }

  mutating func optionalNumber(_ name: String, in range: ClosedRange<Double>) throws -> Double? {
    guard let value = take(name) else { return nil }
    guard case .number(let number)? = AddonValue(value), range.contains(number) else {
      throw CommandError("Expected \(name) from \(range.lowerBound) to \(range.upperBound)")
    }
    return number
  }

  /// The app reads the file. Relative paths would depend on the caller.
  mutating func path(_ name: String, of content: String) throws -> String? {
    guard let value = take(name) else { return nil }
    guard let file = value as? String, file.hasPrefix("/") else {
      throw CommandError("Expected the absolute path of \(content) in \(name)")
    }
    return file
  }

  /// Without a value it is false.
  mutating func flag(_ name: String) throws -> Bool { try optionalFlag(name) ?? false }

  mutating func optionalFlag(_ name: String) throws -> Bool? {
    known.append(name)
    return try Self.flag(name, from: &rest)
  }

  static func flag(_ name: String, from fields: inout Message) throws -> Bool? {
    guard let value = fields.removeValue(forKey: name) else { return nil }
    guard case .bool(let flag)? = AddonValue(value) else {
      throw CommandError("Expected \(name) as true or false")
    }
    return flag
  }

  mutating func choice<Value: RawRepresentable & CaseIterable>(_ name: String) throws -> Value?
  where Value.RawValue == String {
    known.append(name)
    return try Self.choice(name, from: &rest)
  }

  static func choice<Value: RawRepresentable & CaseIterable>(
    _ name: String, from fields: inout Message
  ) throws -> Value? where Value.RawValue == String {
    guard let value = fields.removeValue(forKey: name) else { return nil }
    guard let choice = (value as? String).flatMap(Value.init(rawValue:)) else {
      let known = Value.allCases.map(\.rawValue).joined(separator: ", ")
      throw CommandError("Expected \(name) as one of \(known)")
    }
    return choice
  }

  /// Somebody else reads the fields in others.
  func finish(others: [String] = []) throws {
    try Self.expect(rest, only: known + others, in: owner)
  }

  static func expect(_ fields: Message, only known: [String], in owner: String) throws {
    guard let name = Set(fields.keys).subtracting(known).min() else { return }
    let names = Set(known).sorted().joined(separator: ", ")
    throw CommandError("Unknown field \(name) in \(owner). Expected one of \(names)")
  }
}
