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

  /// Read the JSON of a command or of a file.
  @discardableResult static func decode(
    _ json: String, _ content: String = "the values", kibibytes: Int = 16
  ) throws -> Message {
    guard json.utf8.count <= kibibytes << 10, let values = try? Wire.decode(json) else {
      throw CommandError("Expected \(content) as a JSON object of up to \(kibibytes) KiB")
    }
    return values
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
    guard let value = take(name) else { return nil }
    guard case .bool(let flag)? = AddonValue(value) else {
      throw CommandError("Expected \(name) as true or false")
    }
    return flag
  }

  mutating func whole(_ name: String, in range: ClosedRange<Int>) throws -> Int? {
    guard let value = take(name) else { return nil }
    guard case .number(let number)? = AddonValue(value), let whole = Int(exactly: number),
      range.contains(whole)
    else {
      throw CommandError(
        "Expected \(name) as a whole number from \(range.lowerBound) to \(range.upperBound)")
    }
    return whole
  }

  mutating func choice<Value: RawRepresentable & CaseIterable>(_ name: String) throws -> Value?
  where Value.RawValue == String {
    guard let value = take(name) else { return nil }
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
    let hint = "in \(owner). Expected one of \(names)"
    throw CommandError("Unknown field \(name) " + hint, reason: "Unknown field " + hint)
  }
}
