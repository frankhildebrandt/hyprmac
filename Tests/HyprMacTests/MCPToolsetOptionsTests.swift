import Foundation
import Testing

@Test(arguments: [[], ["--help"], ["mcp", "--help"]])
func helpNamesAllMCPToolsetsWithoutHidingCLICommands(_ arguments: [String]) throws {
  let fixture = try ToolFixture()
  try fixture.install(.voice)
  let help = try fixture.run(arguments)
  try #require(help.status == 0, "\(help.output)")
  let header = try #require(help.output.split(separator: "\n").first)
  #expect(header.contains("hyprmacctl mcp [--toolsets"))
  for name in ["avatar", "windows", "terminal", "browser", "voice"] {
    #expect(header.contains(name))
  }
  if arguments.first == "mcp" {
    #expect(help.output.contains("hyprmacctl mcp --toolsets avatar,windows"))
    #expect(!help.output.contains("hyprmacctl voice status"))
  } else {
    #expect(help.output.contains("hyprmacctl voice status"))
  }
}

@Test(arguments: [
  (["--toolsets"], "Expected"), (["--toolsets", ""], "Empty"),
  (["--toolsets", ",avatar"], "Empty"), (["--toolsets", "avatar,"], "Empty"),
  (["--toolsets", "avatar,,voice"], "Empty"), (["--toolsets", "avatar,other"], "other"),
  (["--toolsets", "desktop"], "desktop"), (["--toolsets", "Avatar"], "Avatar"),
  (["--toolsets", "avatar, windows"], "Unknown"), (["--toolsets", "all"], "Unknown"),
  (["--toolsets=avatar"], "Expected"), (["--toolset", "avatar"], "Expected"),
  (["avatar"], "Expected"), (["--toolsets", "avatar", "windows"], "Expected"),
  (["--toolsets", "avatar", "--toolsets", "voice"], "Expected"),
  (["--help", "--toolsets", "avatar"], "Expected"),
])
func invalidMCPToolsetOptionsFailOnStandardError(_ options: [String], _ reason: String) throws {
  let fixture = try ToolFixture()
  let errors = Pipe()
  let result = try fixture.run(["mcp"] + options, standardError: errors)
  let message = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
  #expect(result.status != 0)
  #expect(result.output.isEmpty)
  #expect(message.contains(reason))
  #expect(message.contains("hyprmacctl mcp [--toolsets"))
}
