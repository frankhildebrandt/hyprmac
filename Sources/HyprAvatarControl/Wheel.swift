import Foundation
import HyprIPC

/// One line per field, in clockwise order from the top.
struct Wheel {
  let entries: [String]
  var text: AddonValue { .text(entries.joined(separator: "\n")) }

  /// Ensure every field can be reached and only the app can pick the result of a draw.
  static func check(_ functions: [String: AddonFunction]) throws {
    guard let fill = functions["fill"]?.parameters, fill.count == 1,
      let entries = fill["entries"], entries.kind == .string, entries.choices == nil
    else { throw CommandError("A wheel needs fill with one string parameter entries") }
    guard try Wheel(entries.standard).text == entries.standard else {
      throw CommandError("Separate the default entries with newlines and trim each line")
    }
    guard let field = functions["spin"]?.parameters["field"], field.kind == .integer,
      field.minimum == 1, field.maximum == 12, field.standard == .number(1)
    else { throw CommandError("A wheel needs spin.field as an integer from 1 to 12, default 1") }
    guard functions["draw"]?.parameters.isEmpty == true else {
      throw CommandError("A wheel needs draw without parameters")
    }
  }

  init(_ value: AddonValue?) throws {
    guard case .text(let text) = value else { throw CommandError("Expected entries as text") }
    let lines = text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
    guard (2...12).contains(lines.count) else {
      throw CommandError("Expected entries as 2 to 12 lines, one entry per line")
    }
    entries = try lines.enumerated().map { index, line in
      let entry = line.trimmingCharacters(in: .whitespaces)
      guard
        entry.unicodeScalars.contains(where: {
          !$0.properties.isDefaultIgnorableCodePoint && !$0.properties.isWhitespace
            && $0.properties.generalCategory != .control
        })
      else { throw CommandError("Empty entry on line \(index + 1)") }
      guard entry.count <= 12 else {
        throw CommandError("Shorten the entry on line \(index + 1) to at most 12 characters")
      }
      return entry
    }
  }
}

extension Prop {
  /// Resolve a live draw before applying the same spin to the stage and the opening of a talk.
  package func draw(
    _ name: String, _ values: String, of addon: Addon, at now: Date,
    choosing pick: (ClosedRange<Int>) -> Int
  ) throws -> (command: [String], reply: Message)? {
    guard addon.manifest.isWheel && name == "draw" else { return nil }
    try requireIdle(at: now)
    guard try AddonFunction.decode(values).isEmpty else {
      throw CommandError("Use draw with {} for a random choice or spin with a field to choose it")
    }
    let wheel = try Wheel(calls["fill"]?.values["entries"])
    let field = pick(1...wheel.entries.count)
    var target: Message = ["field": field]
    if case .number(let turns) = addon.manifest.functions["spin"]?.defaults["turns"] {
      target["turns"] = turns
    }
    let command = [AvatarCommand.callProp.rawValue, id, "spin", try Wire.encode(target)]
    return (command, ["accepted": true, "field": field, "text": wheel.entries[field - 1]])
  }

  /// The same number on another list would announce a different winner.
  package func canShare(_ name: String, of addon: Addon, with other: Prop) -> Bool {
    guard addon.manifest.isWheel && name == "spin" else { return true }
    return self.addon == other.addon && calls["fill"]?.values == other.calls["fill"]?.values
  }
}

extension AddonCalls {
  /// Values from an older add-on can fit each parameter but disagree about the field count.
  mutating func checkWheel(of addon: Addon) {
    let entries = self["fill"]?.values["entries"]
    guard let wheel = try? Wheel(entries), wheel.text == entries,
      case .number(let field) = self["spin"]?.values["field"], field <= Double(wheel.entries.count)
    else {
      let defaults = AddonCalls(of: addon)
      self["fill"] = defaults["fill"]
      self["spin"] = defaults["spin"]
      return
    }
  }
}
