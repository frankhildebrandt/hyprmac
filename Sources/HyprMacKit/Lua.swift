import Foundation
import HyprConfig

enum Lua {
  static func read(_ url: URL) throws -> [[String]] {
    try LuaReader.read(
      url,
      declarations: #"""
        local function workspace(name, options, ...)
          assert(type(name) == "string" or type(name) == "number", "Expected a workspace name")
          assert(type(options) == "table" and select("#", ...) == 0, "Expected workspace options")
          for key, value in pairs(options) do
            assert(key == "monitor" or key == "layout", "Unknown workspace option: "..tostring(key))
            assert(type(value) == "string", "Expected a string for "..key)
          end
          record("workspace")(name, options.monitor, options.layout or "dwindle")
        end
        setfenv(config, {option=record("option"),bind=record("bind"),rule=record("rule"),
          workspace=workspace,
          stream=record("stream"),live_resize=record("live_resize"),bezier=record("bezier"),
          pairs=pairs,ipairs=ipairs,tostring=tostring,tonumber=tonumber,
          math=math,string=string,table=table})
        """#)
  }
}
