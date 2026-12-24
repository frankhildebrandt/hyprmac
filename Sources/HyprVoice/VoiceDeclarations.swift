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
    \#(VoiceWord.declaration)
    setfenv(config, {option=record("option"), app=app, word=word,
                     replace=record("replace"), bind=record("bind")})
    """#
}
