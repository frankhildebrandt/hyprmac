import Foundation
import TerminalWindow
import Testing

extension SessionTests {
  @Test func closingOneTerminalReapsItsChildWhileTheOtherKeepsRunning() async throws {
    let other = try start()
    _ = try other.attach()
    let grid = try #require(Grid(width: 824, height: 500, scale: 1, cellWidth: 10, cellHeight: 20))
    let program = PTYProgram.shell(
      home: fixture.deletingLastPathComponent(), loginShell: fixture.path)
    var first: PTYSession? = try PTYSession(program: program, grid: grid)
    let pid = try #require(first?.pid)
    try first?.expect(Data("pid=\(pid) 80x24".utf8))
    #expect(pid != other.pid)
    #expect(first?.canCloseWithoutConfirmation == true)
    first = nil

    let deadline = ContinuousClock.now + .seconds(2)
    while kill(pid, 0) == 0 && ContinuousClock.now < deadline {
      try await Task.sleep(for: .milliseconds(10))
    }
    let status = waitpid(pid, nil, WNOHANG)
    let error = errno
    #expect(status == -1 && error == ECHILD)
    try other.send(TerminalInput("ok\r"))
    try other.expect(Data("\r\n\u{1B}[38;2;117;209;180mok\u{1B}[0m".utf8))
    #expect(other.canCloseWithoutConfirmation)
  }
}
