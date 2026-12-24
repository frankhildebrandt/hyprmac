/// The calls that the personal Lua file may use.
enum TerminalDeclarations {
  /// Every row starts with the line of its call, for the checks after loading.
  static let program = #"""
    local function located(declare)
      return function(...)
        local caller = debug.getinfo(2, "Sl")
        local line = caller and caller.source == "@config.lua" and caller.currentline
        declare(...)
        lines[#lines] = (line or "") .. "\t" .. lines[#lines]
      end
    end
    local function project(path, options, ...)
      assert(type(path) == "string" and select("#", ...) == 0, "Expected a project path and options")
      assert(type(options) == "table" and next(options), "Expected shader options")
      local types = {background_shader="string", background_shader_opacity="number", background_opacity="number"}
      for key, value in pairs(options) do
        assert(types[key] == type(value) and value ~= "", "Invalid project shader option")
      end
      record("project")(path, options.background_shader or "",
        options.background_shader_opacity or "", options.background_opacity or "")
    end
    local function shader(name, values, ...)
      assert(type(name) == "string" and select("#", ...) == 0 and type(values) == "table")
      local args = {name}
      for key,value in pairs(values) do
        assert(type(key) == "string" and type(value) == "number" and #args < 9)
        args[#args + 1] = key
        args[#args + 1] = value
      end
      record("shader")(unpack(args))
    end
    local function tool(name, value, ...)
      assert(select("#", ...) == 0 and type(name) == "string" and type(value) == "table")
      local types = {program="string", args="table", directory="string", reuse="boolean"}
      for k, v in pairs(value) do assert(types[k] == type(v)) end
      assert(value.program and value.directory ~= "")
      local args = value.args or {}
      local count = 0
      for k, v in pairs(args) do
        assert(type(k) == "number" and k > 0 and k % 1 == 0 and k <= #args)
        assert(type(v) == "string")
        count = count + 1
      end
      assert(count == #args)
      record("tool")(name, value.program, value.directory or "", value.reuse ~= false, unpack(args))
    end
    setfenv(config, {option=located(record("option")), bind=located(record("bind")),
                     project=located(project), shader=located(shader), tool=located(tool)})
    """#
}
