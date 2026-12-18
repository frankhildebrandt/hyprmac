extension BrowserSettings {
  static let declarations = #"""
    local function bind(key, ...)
      if type(key) == "table" then
        assert(type(key.global) == "string" and next(key, "global") == nil and
          next(key) == "global", "Expected {global=key}")
        record("bind")("global",key.global,...)
      else
        assert(type(key) == "string", "Expected key")
        record("bind")("local",key,...)
      end
    end
    local function workspace(name, ...)
      assert(type(name) == "string" and select("#", ...) == 0, "Expected workspace name")
      record("workspace")(name)
    end
    local function window(name, options, ...)
      assert(type(name) == "string" and select("#", ...) == 0, "Expected window name and options")
      if options == nil then options = {} end
      assert(type(options) == "table", "Expected window options")
      local types = {workspace="string", mode="string", restore="boolean", autostart="boolean"}
      for k,v in pairs(options) do
        assert(types[k] == type(v), "Invalid window option: "..tostring(k))
      end
      local restore = options.restore
      if restore == nil then restore = true end
      record("window")(name, options.workspace or "default", options.mode or "",
        options.autostart or false, restore)
    end
    setfenv(config, {option=record("option"),bind=bind,workspace=workspace,window=window, pairs=pairs,ipairs=ipairs,
      tostring=tostring,tonumber=tonumber, math=math,string=string,table=table})
    """#
}
