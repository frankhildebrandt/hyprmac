import Foundation
import HyprIPC

/// Version 1 accepts only the schema vocabulary used by the apps. Never resolve references.
enum ToolSchema {
  private static let types: Set<String> = ["string", "boolean", "integer", "number", "object"]

  static func valid(_ schema: Message, depth: Int = 0) -> Bool {
    guard depth <= 12 else { return false }
    let type = schema["type"] as? String
    if let type {
      guard types.contains(type) || (depth > 0 && type == "array") else { return false }
    } else {
      guard depth > 0,
        schema["type"] as? [String] == ["object", "null"]
          || (schema["type"] == nil && schema["anyOf"] != nil)
      else { return false }
    }

    for (key, value) in schema {
      switch key {
      case "type": continue
      case "description":
        guard let text = value as? String, ToolApp.safeText(text) else { return false }
      case "pattern":
        guard type == "string", let pattern = value as? String, pattern.utf8.count <= 256,
          ToolApp.safeText(pattern)
        else { return false }
      case "enum":
        guard type == "string", let values = value as? [String], (1...128).contains(values.count),
          values.allSatisfy(ToolApp.safeText)
        else { return false }
      case "minimum", "maximum":
        guard type == "number" || type == "integer", let number = value as? NSNumber,
          CFGetTypeID(number) != CFBooleanGetTypeID(), number.doubleValue.isFinite
        else { return false }
      case "minLength", "maxLength", "minItems", "maxItems":
        guard let count = value as? NSNumber, CFGetTypeID(count) != CFBooleanGetTypeID(),
          let n = count as? Int, (0...1_048_576).contains(n)
        else { return false }
      case "properties":
        guard let fields = value as? [String: Message], fields.count <= 128,
          fields.keys.allSatisfy(ToolApp.fieldName),
          fields.values.allSatisfy({ valid($0, depth: depth + 1) })
        else { return false }
      case "required":
        guard let fields = schema["properties"] as? Message, let names = value as? [String],
          names.count <= fields.count, Set(names).isSubset(of: fields.keys)
        else { return false }
      case "additionalProperties":
        guard let flag = value as? NSNumber, CFGetTypeID(flag) == CFBooleanGetTypeID() else {
          return false
        }
      case "items":
        guard let child = value as? Message, valid(child, depth: depth + 1) else { return false }
      case "anyOf":
        guard let choices = value as? [Message], (1...16).contains(choices.count),
          choices.allSatisfy({ valid($0, depth: depth + 1) })
        else { return false }
      default: return false
      }
    }
    return true
  }
}
