import Foundation
import HyprConfig

enum Lua {
  /// Call the function of an action while loading and record its commands. It has no access to the
  /// system, so running it later would give the same commands.
  private static let actions = #"""
    local names, collect = {}, nil
    local function run(...)
      assert(collect, "run works only in the function of an action")
      collect(...)
    end
    local function action(name, command, ...)
      assert(not collect, "An action cannot define another action")
      assert(type(name) == "string" and name ~= "", "Expected an action name")
      assert(not names[name], "Duplicate action name: "..name)
      names[name] = true
      local count = 0
      collect = function(...)
        count = count + 1
        record("action")(name, ...)
      end
      if type(command) == "function" then command() else run(command, ...) end
      collect = nil
      assert(count > 0, "Action without a command: "..name)
    end
    """#

  static func read(_ url: URL) throws -> [[String]] {
    try LuaReader.read(
      url,
      declarations: #"""
        local function listSize(values)
          assert(type(values) == "table", "Expected a list")
          local count = 0
          for _ in pairs(values) do count = count + 1 end
          assert(count > 0, "Expected a non-empty list")
          for i = 1, count do assert(values[i] ~= nil, "Expected a dense list") end
          return count
        end
        local function appRows(apps, weights)
          local count = listSize(apps)
          if weights ~= nil then
            assert(listSize(weights) == count, "Expected one weight per row")
          end
          local rows = {}
          for i, row in ipairs(apps) do
            if type(row) == "string" then row = {row} end
            listSize(row)
            for _, app in ipairs(row) do
              assert(type(app) == "string" and not app:find("[,+:]"), "Expected a bundle ID")
            end
            rows[i] = table.concat(row, "+")
            if weights then
              assert(type(weights[i]) == "number", "Expected a numeric row weight")
              rows[i] = weights[i]..":"..rows[i]
            end
          end
          return table.concat(rows, ",")
        end
        local function workspace(name, options, ...)
          assert(type(name) == "string" or type(name) == "number", "Expected a workspace name")
          assert(type(options) == "table" and select("#", ...) == 0, "Expected workspace options")
          for key, value in pairs(options) do
            if key ~= "apps" and key ~= "weights" then
              assert(key == "monitor" or key == "layout", "Unknown workspace option: "..tostring(key))
              assert(type(value) == "string", "Expected a string for "..key)
            end
          end
          local layout = options.layout or "dwindle"
          if options.apps ~= nil or options.weights ~= nil then
            record("workspace")(name, options.monitor, layout, appRows(options.apps, options.weights))
          else
            record("workspace")(name, options.monitor, layout)
          end
        end
        \#(actions)
        setfenv(config, {option=record("option"),bind=record("bind"),rule=record("rule"),
          workspace=workspace,action=action,run=run,
          stream=record("stream"),live_resize=record("live_resize"),bezier=record("bezier"),
          pairs=pairs,ipairs=ipairs,tostring=tostring,tonumber=tonumber,
          math=math,string=string,table=table})
        """#)
  }
}
