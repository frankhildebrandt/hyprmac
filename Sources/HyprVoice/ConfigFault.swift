import HyprIPC

/// Lua repeats source text and values in its messages, and a configuration can hold keys.
/// Only the line and a reason from the program itself leave the file.
enum ConfigFault {
  static func at(_ line: String?, _ reason: String) -> CommandError {
    CommandError("config.lua:" + (line.map { $0 + ":" } ?? "") + " " + reason)
  }

  /// Read only the start of the message. The traceback below it names functions after keys from the file.
  static func lua(_ output: String) -> CommandError {
    // The reader writes these itself when the interpreter leaves no message.
    if ["Lua configuration timed out", "Lua interpreter failed"].contains(output) {
      return at(nil, output)
    }
    let start =
      /[^\n]*?luajit: (?:\(command line\):\d+: )?(?:config\.lua:(\d+): )?(?:\(command line\):\d+: )?/
    guard let match = output.prefixMatch(of: start) else { return at(nil, reason("")) }
    return at(match.1.map(String.init), reason(output[match.range.upperBound...]))
  }

  private static func reason(_ message: Substring) -> String {
    let known =
      /unexpected symbol|unfinished (?:string|long string|long comment)|malformed number|invalid escape sequence|function arguments expected|'(?:=|\)|\(|}|]|:|then|do|until|end|in|<eof>|<name>|<string>)'(?: or 'in')? expected|ambiguous syntax|attempt to compare|Invalid control character|Too many declarations|Expected Lua source up to 256 KiB|Instruction budget exceeded/
    if let match = message.prefixMatch(of: known) { return String(match.0) }
    let misuse =
      /attempt to (call|index|concatenate|get length of|perform arithmetic on) .*\ba (nil|boolean|number|string|table|function) value/
    if let match = message.prefixMatch(of: misuse) {
      return "attempt to \(match.1) a \(match.2) value"
    }
    if message.hasPrefix("assertion failed!") { return "Invalid app or word declaration" }
    return "Lua could not run this file"
  }
}
