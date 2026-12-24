import HyprIPC

/// One call in the Lua file and the line it stands on.
package struct LuaDeclaration {
  package let line: String?
  package let fields: [String]

  /// Run a check after loading. A mistake names the line of the call and nothing from the file.
  package func check(_ body: ([String]) throws -> Void) throws {
    do { try body(fields) } catch let error as CommandError {
      throw LuaFault.at(line, error.reason)
    }
  }
}
