import Foundation
import TerminalWindow
import Testing

private final class Token {}

@Suite(.serialized) struct SessionTests {
  let fixture = Bundle(for: Token.self).bundleURL.deletingLastPathComponent()
    .appending(path: "HyprTermFixture")

  func start() throws -> PTYSession {
    let grid = try #require(Grid(width: 824, height: 500, scale: 1, cellWidth: 10, cellHeight: 20))
    return try PTYSession(fixture: fixture, grid: grid)
  }

  @Test func fixtureHasItsOwnControllingTerminalAndInitialGrid() throws {
    let session = try start()
    let bytes = try session.receive(timeout: 2000)
    #expect(String(decoding: bytes, as: UTF8.self) == "pid=\(session.pid) 80x24")
    #expect(session.pid != getpid())
  }
}

extension SessionTests {
  @Test func firstViewReceivesTheSnapshotAtThePTYSize() throws {
    let session = try start()
    _ = try session.receive(timeout: 2000)
    let view = try session.attach()
    #expect(try view.text() == "pid=\(session.pid) 80x24")
    #expect(try view.state().columns == 80)
    #expect(try view.state().rows == 24)
  }
}

extension SessionTests {
  @Test func attachedViewShowsOneLiveUTF8Echo() throws {
    let session = try start()
    _ = try session.receive(timeout: 2000)
    let view = try session.attach()
    try session.send(TerminalInput("ä界"))
    try session.send(TerminalInput("\r"))
    _ = try session.receive(timeout: 2000)
    #expect(try view.text() == "pid=\(session.pid) 80x24\nä界")
  }
}

extension SessionTests {
  @Test func detachedResizeIsVisibleInANewSnapshotOfTheSameProcess() throws {
    let session = try start()
    _ = try session.receive(timeout: 2000)
    let previous = try session.attach()
    try session.send(TerminalInput("ok\r"))
    _ = try session.receive(timeout: 2000)
    session.detach()
    let smaller = try #require(
      Grid(width: 664, height: 380, scale: 1, cellWidth: 10, cellHeight: 20))
    try session.resize(smaller)
    _ = try session.receive(timeout: 2000)
    let next = try session.attach()
    #expect(try previous.state().columns == 80)
    #expect(try next.state().columns == 64)
    #expect(try next.state().rows == 18)
    #expect(try next.text() == "pid=\(session.pid) 80x24\nok\npid=\(session.pid) 64x18")
  }
}

extension SessionTests {
  @Test func detachedSessionsRejectInput() throws {
    let session = try start()
    _ = try session.attach()
    session.detach()
    #expect(throws: (any Error).self) { try session.send(TerminalInput("x")) }
  }
}

extension SessionTests {
  @Test func closingTheFixtureReapsOnlyItsOwnChild() throws {
    let session = try start()
    _ = try session.receive(timeout: 2000)
    _ = try session.attach()
    try session.send(TerminalInput("d", control: true))
    #expect(try session.waitForExit() == 0)
    #expect(waitpid(session.pid, nil, WNOHANG) == -1)
    #expect(errno == ECHILD)
  }
}

extension SessionTests {
  @Test func onlyThePTYOwnerAnswersCursorQueries() throws {
    let session = try start()
    _ = try session.receive(timeout: 2000)
    _ = try session.attach()
    try session.send(TerminalInput("e", control: true))
    #expect(try session.receive(timeout: 2000) == Data("\u{1B}[3;5H\u{1B}[6n".utf8))
    #expect(try session.receive(timeout: 2000) == Data("OK".utf8))
    try session.send(TerminalInput("d", control: true))
    #expect(try session.waitForExit() == 0)
  }
}

extension SessionTests {
  @Test func resizingAnAttachedViewReportsContentPixelsWithoutPadding() throws {
    let session = try start()
    _ = try session.receive(timeout: 2000)
    let view = try session.attach()
    let retina = try #require(
      Grid(width: 1280, height: 720, scale: 2, cellWidth: 19, cellHeight: 40))
    try session.resize(retina)
    try session.send(TerminalInput("p", control: true))
    #expect(try session.receive(timeout: 2000) == Data("1216x680".utf8))
    #expect(try view.state().columns == 64)
    #expect(try view.state().rows == 17)
  }
}
