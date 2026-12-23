import Foundation
import HyprIPC

/// Version 1 accepts only the schema vocabulary used by the apps. Never resolve references.
enum ToolSchema {
  private static let types: Set<String> = ["string", "boolean", "integer", "number", "object"]

  /// Check CLI values without running patterns from a catalog. The app validates the payload.
  static func accepts(_ value: String, as schema: Message) -> Bool {
    switch schema["type"] as? String {
    case "string":
      if let choices = schema["enum"] as? [String], !choices.contains(value) { return false }
      if let min = schema["minLength"] as? Int, value.count < min { return false }
      if let max = schema["maxLength"] as? Int, value.count > max { return false }
      return true
    case "boolean": return Bool(value) != nil
    case "integer", "number":
      if schema["type"] as? String == "integer", Int(value) == nil { return false }
      guard let number = Double(value), number.isFinite else { return false }
      if let min = schema["minimum"] as? Double, number < min { return false }
      if let max = schema["maximum"] as? Double, number > max { return false }
      return true
    case "object": return (try? Wire.decode(value)) != nil
    default: return false
    }
  }

  static func valid(_ schema: Message, depth: Int = 0) -> Bool {
    guard depth <= 12 else { return false }
    let type = schema["type"] as? String
    let nullableObject = schema["type"] as? [String] == ["object", "null"]
    if let type {
      guard types.contains(type) || (depth > 0 && type == "array") else { return false }
    } else {
      guard depth > 0,
        nullableObject || (schema["type"] == nil && schema["anyOf"] != nil)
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
          Set(values).count == values.count, values.allSatisfy(ToolApp.safeText)
        else { return false }
      case "minimum", "maximum":
        guard type == "number" || type == "integer", let number = value as? NSNumber,
          CFGetTypeID(number) != CFBooleanGetTypeID(), number.doubleValue.isFinite
        else { return false }
      case "minLength", "maxLength", "minItems", "maxItems":
        guard type == (key.hasSuffix("Length") ? "string" : "array"),
          let count = value as? NSNumber, CFGetTypeID(count) != CFBooleanGetTypeID(),
          let n = count as? Int, (0...1_048_576).contains(n)
        else { return false }
      case "properties":
        guard type == "object" || nullableObject,
          let fields = value as? [String: Message], fields.count <= 128,
          fields.keys.allSatisfy(ToolApp.fieldName),
          fields.values.allSatisfy({ valid($0, depth: depth + 1) })
        else { return false }
      case "required":
        guard let fields = schema["properties"] as? Message, let names = value as? [String],
          Set(names).count == names.count, Set(names).isSubset(of: fields.keys)
        else { return false }
      case "additionalProperties":
        guard type == "object" || nullableObject, let flag = value as? NSNumber,
          CFGetTypeID(flag) == CFBooleanGetTypeID()
        else { return false }
      case "items":
        guard type == "array", let child = value as? Message, valid(child, depth: depth + 1)
        else { return false }
      case "anyOf":
        guard let choices = value as? [Message], (1...16).contains(choices.count),
          choices.allSatisfy({ valid($0, depth: depth + 1) })
        else { return false }
      default: return false
      }
    }
    for (low, high) in [
      ("minimum", "maximum"), ("minItems", "maxItems"), ("minLength", "maxLength"),
    ] {
      if let min = schema[low] as? Double, let max = schema[high] as? Double, min > max {
        return false
      }
    }
    return true
  }
}
