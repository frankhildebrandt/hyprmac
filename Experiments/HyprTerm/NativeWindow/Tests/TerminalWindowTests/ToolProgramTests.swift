import Foundation
import TerminalWindow
import Testing

extension ToolSettingsTests {
  @Test func launchingAToolPassesItsArgumentsLiterallyInTheSelectedDirectory() throws {
    let home = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let project = home.appending(path: "Test Project")
    try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: home) }
    try "ok".write(to: project.appending(path: "literal file"), atomically: true, encoding: .utf8)
    let settings = try read(
      """
      tool("echo", { program = "printf", directory = "~/Test Project",
        args = {"<%s>", "a b", "$HOME", "; echo", ""} })
      tool("read", { program = "/bin/cat", directory = "~/Test Project", args = {"literal file"} })
      """)
    let grid = try #require(Grid(width: 824, height: 500, scale: 1, cellWidth: 10, cellHeight: 20))
    try #require(settings.tools.count == 2)
    for (tool, output) in zip(settings.tools, ["<a b><$HOME><; echo><>", "ok"]) {
      let program = try #require(PTYProgram.tool(tool, home: home))
      #expect(program.directory?.path == project.path)
      #expect(program.environment.contains("HOME=" + home.path))
      #expect(program.environment.contains("TERM=xterm-256color"))
      #expect(program.arguments == [program.executable] + tool.arguments)
      let session = try PTYSession(program: program, grid: grid)
      try session.expect(Data(output.utf8))
      #expect(try session.waitForExit() == 0)
    }
  }
}

extension ToolSettingsTests {
  @Test func aRunningToolAloneOnItsPTYIsNeverAnIdleShell() throws {
    let home = FileManager.default.temporaryDirectory
    let config = try read(#"tool("reader", { program = "/bin/cat" })"#)
    let tool = try #require(config.tools.first)
    let program = try #require(PTYProgram.tool(tool, home: home))
    let grid = try #require(Grid(width: 824, height: 500, scale: 1, cellWidth: 10, cellHeight: 20))
    let session = try PTYSession(program: program, grid: grid)
    _ = try session.attach()
    try session.send(TerminalInput("ok\r"))
    try session.expect(Data("ok\r\nok\r\n".utf8))
    #expect(session.foregroundProgram == "cat")
    #expect(!session.canCloseWithoutConfirmation)
    try session.send(TerminalInput("d", control: true))
    #expect(try session.waitForExit() == 0)
  }

  @Test func aMissingProgramOrWorkingFolderCannotFallBackToAShell() throws {
    let home = FileManager.default.temporaryDirectory
    let settings = try read(
      """
      tool("missing", { program = "hyprterm-not-installed-7d3a" })
      tool("bad", { program = "~" .. "/not-a-command" })
      tool("folder", { program = "/tmp" })
      tool("bad-dir", { program = "cat", directory = "~/absent-\(UUID())" })
      """)
    try #require(settings.tools.count == 4)
    for tool in settings.tools {
      #expect(PTYProgram.tool(tool, home: home) == nil)
    }
  }
}

extension ToolSettingsTests {
  @Test func onlyAnExplicitNewShellMayFallBackToTheAccountShell() throws {
    let home = FileManager.default.temporaryDirectory
    let config = try read(#"tool("reader", { program = "/bin/cat" })"#)
    let unavailable = config.launch(tool: "other", home: home)
    #expect(unavailable.tool == nil)
    #expect(unavailable.program == nil)
    let reader = config.launch(tool: "reader", home: home)
    #expect(reader.tool?.name == "reader")
    #expect(reader.program?.executable == "/bin/cat")
    let shell = config.launch(tool: nil, home: home)
    #expect(shell.tool == nil)
    #expect(shell.program?.arguments.first?.hasPrefix("-") == true)
  }
}

extension ToolSettingsTests {
  @Test func aWorkingDirectoryCanBeASymbolicLinkToAProject() throws {
    let home = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let target = home.appending(path: "Actual Folder")
    try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: home) }
    try FileManager.default.createSymbolicLink(
      at: home.appending(path: "Work"), withDestinationURL: target)
    let settings = try read(#"tool("demo", {program="cat", directory="~/Work"})"#)
    let program = try #require(settings.launch(tool: "demo", home: home).program)
    #expect(
      program.directory?.resolvingSymlinksInPath().path == target.resolvingSymlinksInPath().path)
  }
}

@Test func theToolSearchPathDoesNotChangeTheLoginShellEnvironment() {
  let shell = PTYProgram.shell(home: FileManager.default.temporaryDirectory)
  #expect(shell.environment.contains("PATH=/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin"))
}
