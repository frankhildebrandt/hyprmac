import Foundation
import TerminalWindow
import Testing

private final class Token {}

@Suite(.serialized) struct SessionTests {
  let fixture = Bundle(for: Token.self).bundleURL.deletingLastPathComponent()
    .appending(path: "HyprTermFixture")

  func start() throws -> PTYSession {
    let grid = try #require(Grid(width: 824, height: 500, scale: 1, cellWidth: 10, cellHeight: 20))
    let session = try PTYSession(program: .fixture(fixture), grid: grid)
    try session.expect(Data("pid=\(session.pid) 80x24".utf8))
    return session
  }

  @Test func fixtureHasItsOwnControllingTerminalAndInitialGrid() throws {
    let session = try start()
    #expect(session.pid != getpid())
  }

  @Test func firstViewReceivesTheSnapshotAtThePTYSize() throws {
    let session = try start()
    let view = try session.attach()
    #expect(try view.text() == "pid=\(session.pid) 80x24")
    #expect(try view.state().columns == 80)
    #expect(try view.state().rows == 24)
  }

  @Test func attachedViewShowsOneLiveUTF8Echo() throws {
    let session = try start()
    let view = try session.attach()
    try session.send(TerminalInput("ä界"))
    try session.send(TerminalInput("\r"))
    try session.expect(Data("\r\n\u{1B}[38;2;117;209;180mä界\u{1B}[0m".utf8))
    #expect(try view.text() == "pid=\(session.pid) 80x24\nä界")
  }

  @Test func detachedResizeIsVisibleInANewSnapshotOfTheSameProcess() throws {
    let session = try start()
    let previous = try session.attach()
    try session.send(TerminalInput("ok\r"))
    try session.expect(Data("\r\n\u{1B}[38;2;117;209;180mok\u{1B}[0m".utf8))
    session.detach()
    let smaller = try #require(
      Grid(width: 664, height: 380, scale: 1, cellWidth: 10, cellHeight: 20))
    try session.resize(smaller)
    try session.expect(Data("\r\npid=\(session.pid) 64x18".utf8))
    let next = try session.attach()
    #expect(try previous.state().columns == 80)
    #expect(try next.state().columns == 64)
    #expect(try next.state().rows == 18)
    #expect(try next.text() == "pid=\(session.pid) 80x24\nok\npid=\(session.pid) 64x18")
  }

  @Test func detachedSessionsRejectInput() throws {
    let session = try start()
    _ = try session.attach()
    session.detach()
    #expect(throws: (any Error).self) { try session.send(TerminalInput("x")) }
  }

  @Test func closingTheFixtureReapsOnlyItsOwnChild() throws {
    let session = try start()
    _ = try session.attach()
    try session.send(TerminalInput("d", control: true))
    #expect(try session.waitForExit() == 0)
    #expect(waitpid(session.pid, nil, WNOHANG) == -1)
    #expect(errno == ECHILD)
  }

  @Test func onlyThePTYOwnerAnswersCursorQueries() throws {
    let session = try start()
    _ = try session.attach()
    try session.send(TerminalInput("e", control: true))
    try session.expect(Data("\u{1B}[3;5H\u{1B}[6nOK".utf8))
    try session.send(TerminalInput("d", control: true))
    #expect(try session.waitForExit() == 0)
  }

  @Test func resizingAnAttachedViewReportsContentPixelsWithoutPadding() throws {
    let session = try start()
    let view = try session.attach()
    let retina = try #require(
      Grid(width: 1280, height: 720, scale: 2, cellWidth: 19, cellHeight: 40))
    try session.resize(retina)
    try session.send(TerminalInput("p", control: true))
    try session.expect(Data("1216x680".utf8))
    #expect(try view.state().columns == 64)
    #expect(try view.state().rows == 17)
  }
}

extension SessionTests {
  @Test func theFixtureNeverSharesShellArgumentsOrEnvironment() throws {
    let program = PTYProgram.fixture(fixture)
    #expect(program.arguments == [fixture.path])
    #expect(program.environment == ["TERM=xterm-256color"])
    #expect(program.directory == nil)
    let grid = try #require(Grid(width: 824, height: 500, scale: 1, cellWidth: 10, cellHeight: 20))
    let session = try PTYSession(program: program, grid: grid)
    try session.expect(Data("pid=\(session.pid) 80x24".utf8))
  }
}
