import Foundation
import HyprConfig
import HyprIPC

/// One call in the Lua file and the line it stands on.
struct VoiceDeclaration {
  let line: String?
  let row: [String]

  static func read(_ url: URL) throws -> [Self] {
    var line: String?
    return try LuaReader.read(url, declarations: program).compactMap { row in
      guard row.first == "line" else { return Self(line: line, row: row) }
      line = row.last.flatMap { $0.isEmpty ? nil : $0 }
      return nil
    }
  }

  /// Every call notes its line for the checks after loading.
  /// The line goes straight into the list of the reader, so it does not count towards the size limit.
  private static let program = #"""
    local function located(declare)
      return function(...)
        local caller = debug.getinfo(2, "Sl")
        local line = caller and caller.source == "@config.lua" and caller.currentline
        lines[#lines+1] = "line\t" .. (line or "")
        declare(...)
      end
    end
    local seen = {}
    local function app(bundle, options, ...)
      assert(type(bundle) == "string" and bundle:match("^[%w%._%-]+$") and #bundle <= 256)
      assert(not seen[bundle] and type(options) == "table" and select("#", ...) == 0)
      seen[bundle] = true
      for key, value in pairs(options) do
        record("app")(bundle, key, value)
      end
    end
    \#(VoiceWord.declaration)
    setfenv(config, {option=located(record("option")), app=located(app), word=located(word),
                     replace=located(record("replace")), bind=located(record("bind"))})
    """#
}
