import Foundation
import HyprConfig
import HyprIPC

/// One call in the Lua file and the line it stands on.
struct VoiceDeclaration {
  let line: String?
  let row: [String]

  static func read(_ url: URL) throws -> [Self] {
    let rows: [[String]]
    do { rows = try LuaReader.read(url, declarations: program) } catch let error as CommandError {
      throw ConfigFault.lua(error.message)
    }
    var line: String?
    return rows.compactMap { row in
      if row.first == "line" {
        line = row.last
        return nil
      }
      defer { line = nil }
      return Self(line: line, row: row)
    }
  }

  /// The line goes straight into the list of the reader, so it does not count towards the size limit.
  private static let program = #"""
    local plain = record
    local function record(kind)
      return function(...)
        for level = 2, 3 do
          local caller = debug.getinfo(level, "Sl")
          if caller and caller.source == "@config.lua" then
            lines[#lines+1] = "line\t" .. caller.currentline
            break
          end
        end
        plain(kind)(...)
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
    setfenv(config, {option=record("option"), app=app, word=word, replace=record("replace"),
                     bind=record("bind")})
    """#
}
