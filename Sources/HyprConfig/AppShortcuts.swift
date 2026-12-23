import HyprIPC

/// Shortcuts from an app's own Lua file. Global ones also work while another app is active.
package struct AppShortcuts: Equatable, Sendable {
  package private(set) var local: [String: [String]] = [:]
  package private(set) var global: [String: [String]] = [:]
  private var used = Set<Shortcut>()

  package init() {}

  /// Provides bind(key, command...) and bind({global=key}, command...) to the Lua file.
  package static let declaration = #"""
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
    """#

  /// Add one recorded declaration. The app validates the command itself.
  package mutating func bind(_ fields: [String], validate: ([String]) throws -> Void) throws {
    guard fields.count >= 4 else { throw CommandError("Expected a shortcut and a command") }
    let key = fields[2].lowercased()
    guard try used.insert(Shortcut(key)).inserted else {
      throw CommandError("Duplicate shortcut " + key)
    }
    let args = Array(fields.dropFirst(3))
    try validate(args)
    if fields[1] == "global" { global[key] = args } else { local[key] = args }
  }
}
