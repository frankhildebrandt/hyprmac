import Foundation
import HyprIPC

/// A named program from the user's HyprTerm configuration. A project may only set appearance.
public struct TerminalTool: Equatable, Sendable {
  public let name: String
  public let program: String
  public let arguments: [String]
  public let directory: String?
  public let reuse: Bool

  init?(_ fields: [String]) {
    guard fields.count >= 5, let command = try? TerminalToolCommand(fields[1]),
      fields[2].hasPrefix("/") || fields[2].hasPrefix("~/")
        || fields[2].wholeMatch(of: /[A-Za-z0-9_][A-Za-z0-9_.+-]*/) != nil,
      fields[3].isEmpty || fields[3] == "~" || fields[3].hasPrefix("/") || fields[3].hasPrefix("~/")
    else { return nil }
    name = command.name
    program = fields[2]
    directory = fields[3].isEmpty ? nil : fields[3]
    reuse = fields[4] == "true"
    arguments = Array(fields.dropFirst(5))
  }
}

extension WindowSettings {
  public func launch(tool name: String?, home: URL) -> (tool: TerminalTool?, program: PTYProgram?) {
    guard let name else { return (nil, .shell(home: home)) }
    guard let tool = tools.first(where: { $0.name == name }) else { return (nil, nil) }
    return (tool, .tool(tool, home: home))
  }
}
