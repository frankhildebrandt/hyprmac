import Foundation
import TerminalWindow
import Testing

extension SessionTests {
  @Test func workingDirectoryFollowsTheShellThroughASymlinkAndBack() throws {
    let home = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let project = home.appending(path: "Projekt Ä/Sources")
    let link = home.appending(path: "alias")
    try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: home) }
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: project)
    try """
    stty -echo
    cd alias || exit 35
    print -rn -- entered
    read -r -t 10 || exit 36
    cd || exit 37
    print -rn -- home
    read -r -t 10 || exit 38
    exit 0
    """.write(to: home.appending(path: ".zshrc"), atomically: true, encoding: .utf8)
    let grid = try #require(Grid(width: 824, height: 500, scale: 1, cellWidth: 10, cellHeight: 20))
    let session = try PTYSession(program: .shell(home: home, loginShell: "/bin/zsh"), grid: grid)
    _ = try session.attach()
    try session.expect(Data("entered".utf8))
    #expect(
      session.workingDirectory?.resolvingSymlinksInPath().path
        == project.resolvingSymlinksInPath().path)
    try session.send(TerminalInput("\r"))
    try session.expect(Data("home".utf8))
    #expect(
      session.workingDirectory?.resolvingSymlinksInPath().path
        == home.resolvingSymlinksInPath().path)
    try session.send(TerminalInput("\r"))
    #expect(try session.waitForExit() == 0)
    #expect(session.workingDirectory == nil)
  }
}

extension SessionTests {
  @Test func sessionLabelsFollowTheForegroundProgramWithoutUsingTerminalOutput() throws {
    let session = try start()
    _ = try session.attach()
    #expect(session.foregroundProgram == "HyprTermFixture")
    try session.send(TerminalInput("y", control: true))
    try session.send(TerminalInput("this text must stay private"))
    try session.expect(Data("this text must stay private".utf8))
    #expect(session.foregroundProgram == "cat")
    #expect(!session.canCloseWithoutConfirmation)
  }
}
