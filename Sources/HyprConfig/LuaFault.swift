import HyprIPC

/// Everybody can read these messages, and a configuration can hold keys. Lua repeats source text,
/// values and names in its own messages, so only the line and a known reason leave the file.
package enum LuaFault {
  package static func at(_ line: String?, _ reason: String) -> CommandError {
    CommandError("config.lua:" + (line.map { $0 + ":" } ?? "") + " " + reason)
  }

  /// Reads the line and the problem that the reader reports. A broken interpreter reports nothing.
  static func reported(_ output: String) -> CommandError {
    let fields = output.split(separator: "\t", maxSplits: 2, omittingEmptySubsequences: false)
    guard fields.count == 3, fields[0] == "fault",
      let match = fields[2].prefixMatch(
        of: /(?:\(command line\):\d+: )?(?<raised>config\.lua:(?<line>\d+): )?/)
    else { return CommandError("Lua interpreter failed") }
    let line = fields[1].isEmpty ? match.line : fields[1]
    let problem = fields[2][match.range.upperBound...]
    let isOurs = match.raised == nil && problem.first?.isUppercase == true
    return at(line.map(String.init), isOurs ? String(problem) : known(problem))
  }

  /// Our own functions raise fixed texts with a capital letter, but some only check a condition.
  /// Lua starts in lower case, and after a tail call its messages carry no position either.
  private static func known(_ problem: Substring) -> String {
    if problem == "assertion failed!" { return "Invalid declaration" }
    let reasons =
      /unexpected symbol|unfinished (?:string|long string|long comment)|malformed number|invalid escape sequence|function arguments expected|'(?:=|\)|\(|}|]|:|then|do|until|end|in|<eof>|<name>|<string>)'(?: or 'in')? expected|ambiguous syntax|attempt to compare|bad argument #\d+|stack overflow/
    if let match = problem.prefixMatch(of: reasons) { return String(match.0) }
    let misuse =
      /attempt to (call|index|concatenate|get length of|perform arithmetic on) .*\ba (nil|boolean|number|string|table|function) value/
    if let match = problem.prefixMatch(of: misuse) {
      return "attempt to \(match.1) a \(match.2) value"
    }
    return "Lua could not run this file"
  }
}
