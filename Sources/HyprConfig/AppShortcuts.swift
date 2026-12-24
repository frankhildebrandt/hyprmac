import HyprIPC

/// Shortcuts from an app's own Lua file. Global ones also work while another app is active.
package struct AppShortcuts: Equatable, Sendable {
  package private(set) var local: [String: [String]] = [:]
  package private(set) var global: [String: [String]] = [:]
  private var used = Set<Shortcut>()

  private let allowsBareKeys: Bool

  /// Bare keys only work in the app's own window.
  package init(allowsBareKeys: Bool = false) { self.allowsBareKeys = allowsBareKeys }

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
    let isBare = allowsBareKeys && fields[1] == "local"
    guard try used.insert(Shortcut(key, allowsBareKey: isBare)).inserted else {
      throw CommandError("Duplicate shortcut " + key, reason: "Duplicate shortcut")
    }
    let args = Array(fields.dropFirst(3))
    try validate(args)
    if fields[1] == "global" { global[key] = args } else { local[key] = args }
  }
}
