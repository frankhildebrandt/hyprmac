import HyprIPC

enum MCPToolsets {
  private static let apps: [String: ToolApp] = [
    "avatar": .avatar, "windows": .desktop, "browser": .browser,
    "terminal": .terminal, "voice": .voice,
  ]

  private static let names = apps.keys.sorted().joined(separator: ", ")
  static let usage = "hyprmacctl mcp [--toolsets <name,...>] - MCP over stdio (\(names))"

  static let help = """
    \(usage)
    All available toolsets are enabled by default. To limit this MCP process,
    pass one comma-separated list without spaces.
      hyprmacctl mcp --toolsets avatar,windows
    windows includes all HyprMac tools such as app_new_terminal.
    terminal includes HyprTerm tools such as terminal_session_list.
    """

  static func parse(_ arguments: ArraySlice<String>) throws -> [ToolApp] {
    if arguments.isEmpty { return ToolApp.allCases }
    guard arguments.count == 2, arguments.first == "--toolsets", let list = arguments.last else {
      throw CommandError("Expected --help or --toolsets followed by one list.\n\(usage)")
    }
    var selected = Set<ToolApp>()
    for name in list.split(separator: ",", omittingEmptySubsequences: false) {
      guard !name.isEmpty else { throw CommandError("Empty name in --toolsets.\n\(usage)") }
      guard let app = apps[String(name)] else {
        throw CommandError("Unknown toolset \(String(reflecting: name)).\n\(usage)")
      }
      selected.insert(app)
    }
    return ToolApp.allCases.filter(selected.contains)
  }
}
