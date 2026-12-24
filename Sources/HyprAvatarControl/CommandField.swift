import HyprIPC

/// One argument of a command. The rule that describes it to agents also checks its value.
struct CommandField: Sendable {
  let name: String
  let json: String
  let check: @Sendable (String) throws -> Void

  init(_ name: String, _ schema: Message, check: @escaping @Sendable (String) throws -> Void) {
    (self.name, self.check) = (name, check)
    json = (try? Wire.encode(schema)) ?? "{}"
  }

  static func name(_ name: String, _ pattern: String) -> Self {
    Self(name, ["type": "string", "pattern": pattern]) {
      guard ScenePatch.matches($0, pattern) else {
        throw CommandError("Invalid name " + $0, reason: "Invalid name")
      }
    }
  }

  static func number(_ name: String, in range: ClosedRange<Double>) -> Self {
    let (low, high) = (range.lowerBound, range.upperBound)
    return Self(name, ["type": "number", "minimum": low, "maximum": high]) {
      guard let number = Double($0), range.contains(number) else {
        throw CommandError("Expected a number from \(low) to \(high)")
      }
    }
  }

  static func choice<Value: RawRepresentable & CaseIterable>(_ name: String, of _: Value.Type)
    -> Self where Value.RawValue == String
  {
    let known = Value.allCases.map(\.rawValue)
    return Self(name, ["type": "string", "enum": known]) {
      guard known.contains($0) else {
        throw CommandError("Expected \(name) as one of " + known.joined(separator: ", "))
      }
    }
  }

  static let function = name("function", Manifest.namePattern)

  /// Only the add-on knows which values its function takes.
  static let values = Self("values", ["type": "object"]) { try ObjectFields.decode($0) }

  static let slide = Self("slide", ["type": "string", "pattern": Deck.targets]) {
    guard ScenePatch.matches($0, Deck.targets) else {
      throw CommandError(
        "Expected next, previous, first, last, play, pause or the number of a slide")
    }
  }

  static let words = Self("text", ["type": "string", "minLength": 1, "maxLength": Speech.limit]) {
    guard $0.count <= Speech.limit, !Line.all(in: $0).isEmpty else {
      throw CommandError(
        "Expected words of up to \(Speech.limit) characters, not only directions or sounds")
    }
  }

  static let folder = Self("folder", ["type": "string", "pattern": "^/"]) {
    guard $0.hasPrefix("/"), $0.utf8.count <= 1024 else {
      throw CommandError("Expected the absolute path of the add-on folder")
    }
  }

  static let removableAddon = {
    let addon = name("addon", AddonManifest.idPattern)
    return Self("addon", ["type": "string", "pattern": AddonManifest.idPattern]) {
      try addon.check($0)
      guard !AddonManifest.builtIn.contains($0) else {
        throw CommandError($0 + " belongs to HyprAvatar")
      }
    }
  }()
}
