import HyprConfig

extension AvatarSettings {
  /// Lights, props, the voice and watched projects are plain Lua tables. They travel as JSON and use the same checks as MCP.
  /// Every row starts with the line of its call.
  static let declarations =
    AppShortcuts.declaration + "\n" + #"""
      local function json(value)
        local kind = type(value)
        if kind == "number" then
          assert(value == value and math.abs(value) ~= math.huge, "Expected a finite number")
          return string.format("%.10g", value)
        elseif kind == "string" then
          assert(not value:find('[%c"\\]'), "Invalid character in a text")
          return '"'..value..'"'
        end
        assert(kind == "table", "Expected a number, a string or a table")
        local parts = {}
        for _, entry in ipairs(value) do parts[#parts+1] = json(entry) end
        if #parts > 0 then return "["..table.concat(parts, ",").."]" end
        for name, entry in pairs(value) do
          parts[#parts+1] = json(tostring(name))..":"..json(entry)
        end
        return "{"..table.concat(parts, ",").."}"
      end
      local function light(name, scene, ...)
        assert(type(name) == "string" and type(scene) == "table" and select("#", ...) == 0,
          "Expected light(name, { ... })")
        record("light")(name, json(scene))
      end
      local function prop(id, place, ...)
        assert(type(id) == "string" and type(place) == "table" and select("#", ...) == 0,
          "Expected prop(id, { ... })")
        local fields = {id=id}
        for name, value in pairs(place) do fields[name] = value end
        record("prop")(json(fields))
      end
      local function voice(choice, ...)
        assert(type(choice) == "table" and select("#", ...) == 0, "Expected voice({ ... })")
        record("voice")(json(choice))
      end
      local function watch(name, sources, ...)
        assert(type(name) == "string" and type(sources) == "table" and select("#", ...) == 0,
          "Expected watch(name, { ... })")
        record("watch")(name, json(sources))
      end
      local function located(declare)
        return function(...)
          local caller = debug.getinfo(2, "Sl")
          local line = caller and caller.source == "@config.lua" and caller.currentline
          declare(...)
          lines[#lines] = (line or "").."\t"..lines[#lines]
        end
      end
      setfenv(config, {option=located(record("option")),bind=located(bind),light=located(light),prop=located(prop),
        voice=located(voice),watch=located(watch),pairs=pairs,ipairs=ipairs,
        tostring=tostring,tonumber=tonumber,math=math,string=string,table=table})
      """#
}
