import HyprIPC

/// The calls that the personal Lua file may use.
enum VoiceDeclarations {
  static let program = #"""
    local seen = {}
    local function app(bundle, options, ...)
      assert(type(bundle) == "string" and bundle:match("^[%w%._%-]+$") and #bundle <= 256)
      assert(not seen[bundle] and type(options) == "table" and select("#", ...) == 0)
      seen[bundle] = true
      for key, value in pairs(options) do
        record("app")(bundle, key, value)
      end
    end
    local modes = {}
    local function mode(id, options, ...)
      assert(type(id) == "string" and id:match("^[%l%d%-]+$") and #id <= 32 and id ~= "off",
             "Expected a mode name in lowercase")
      assert(not modes[id], "Duplicate mode")
      assert(type(options) == "table" and select("#", ...) == 0, "Expected mode options")
      modes[id] = true
      for key, value in pairs(options) do
        assert(type(value) == "string", "Expected a text")
        record("mode")(id, key, value)
      end
      record("mode")(id)
    end
    \#(VoiceWord.declaration)
    setfenv(config, {option=record("option"), app=app, word=word, mode=mode,
                     replace=record("replace"), bind=record("bind")})
    """#
}
