import Foundation
import TerminalWindow
import Testing

extension SessionTests {
  @Test func zshReadsTheProfileAndInteractiveStartupFilesOnItsOwnPTY() throws {
    let home = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: home, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: home) }
    try "from_profile=ready\n".write(
      to: home.appending(path: ".zprofile"), atomically: true, encoding: .utf8)
    try """
    [[ -t 0 && -o login && -o interactive && $from_profile == ready ]] || exit 32
    [[ $SHELL == /bin/zsh ]] || exit 33
    [[ $HOME -ef $PWD ]] || exit 34
    exit 0
    """.write(to: home.appending(path: ".zshrc"), atomically: true, encoding: .utf8)
    let grid = try #require(Grid(width: 824, height: 500, scale: 1, cellWidth: 10, cellHeight: 20))
    let session = try PTYSession(program: .shell(home: home, loginShell: "/bin/zsh"), grid: grid)
    do {
      let status = try session.waitForExit()
      #expect(status == 0)
    } catch let error as POSIXError where error.code == .ETIMEDOUT {
      if kill(session.pid, SIGKILL) == 0 { _ = try? session.waitForExit() }
      throw error
    }
  }
}
