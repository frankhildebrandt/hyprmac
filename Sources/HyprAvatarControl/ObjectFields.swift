import HyprIPC

/// Reads the fields of one JSON object and names the first fault.
struct ObjectFields {
  private var fields: Message
  private let owner: String

  init(_ value: Any, in owner: String) throws {
    guard let fields = value as? Message else {
      throw CommandError("Expected \(owner) as an object")
    }
    self.fields = fields
    self.owner = owner
  }

  mutating func take(_ name: String) -> Any? { fields.removeValue(forKey: name) }

  mutating func text(_ name: String, limit: Int) throws -> String? {
    guard let value = take(name) else { return nil }
    guard let text = value as? String, 1...limit ~= text.count else {
      throw CommandError("Expected \(name) of \(owner) as a text of 1 to \(limit) characters")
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

  func finish() throws {
    if let name = fields.keys.min() { throw CommandError("Unknown field \(name) in \(owner)") }
  }
}
