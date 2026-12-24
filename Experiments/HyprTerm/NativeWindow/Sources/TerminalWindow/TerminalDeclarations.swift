/// The calls that the personal Lua file may use.
enum TerminalDeclarations {
  static let program = #"""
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
      record("tool")(name, value.program, value.directory or "", value.reuse ~= false,
        unpack(texts(value.args or {})))
    end
    setfenv(config, {option=record("option"), bind=record("bind"),
                     project=project, shader=shader, tool=tool})
    """#
}
