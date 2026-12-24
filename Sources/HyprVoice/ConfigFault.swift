import HyprIPC

/// Lua repeats source text and values in its messages, and a configuration can hold keys.
/// Only the line and a reason from the program itself leave the file.
enum ConfigFault {
  static func at(_ line: String?, _ reason: String) -> CommandError {
    CommandError("config.lua:" + (line.map { $0 + ":" } ?? "") + " " + reason)
  }

  static func lua(_ output: String) -> CommandError {
    let line = output.firstMatch(of: /config\.lua:(\d+):/).map { String($0.1) }
    return at(line, reason(output))
  }

  private static func reason(_ output: String) -> String {
    let known =
      /unexpected symbol|unfinished (?:string|long string|long comment)|malformed number|invalid escape sequence|function arguments expected|'(?:=|\)|\(|}|]|:|then|do|until|end|in|<eof>|<name>|<string>)'(?: or 'in')? expected|ambiguous syntax|attempt to compare|Invalid control character|Too many declarations|Expected Lua source up to 256 KiB|Instruction budget exceeded/
    if let match = output.firstMatch(of: known) { return String(match.0) }
    let misuse =
      /attempt to (call|index|concatenate|get length of|perform arithmetic on) .*?\ba (nil|boolean|number|string|table|function) value/
    if let match = output.firstMatch(of: misuse) {
      return "attempt to \(match.1) a \(match.2) value"
    }
    if output.contains("assertion failed!") { return "Invalid app or word declaration" }
    return "Lua could not run this file"
  }
}
