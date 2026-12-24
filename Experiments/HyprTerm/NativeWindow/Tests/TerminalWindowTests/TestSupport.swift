import Foundation
import HyprIPC
import TerminalWindow
import Testing

/// Without this LuaJIT, HyprTerm cannot read a configuration.
let luaIsInstalled = FileManager.default.isExecutableFile(
  atPath: "/opt/homebrew/opt/luajit/bin/luajit")

/// Cells of 10x20 pixels inside the padding that `Grid` reserves.
func testGrid(columns: Int = 80, rows: Int = 24) throws -> Grid {
  try #require(
    Grid(
      width: columns * 10 + 24, height: rows * 20 + 20, scale: 1, cellWidth: 10, cellHeight: 20))
}

/// Ask the control socket of this test process, as the CLI does.
func terminalReply(
  _ method: String, _ params: String = "{}", session: UUID
) async throws -> Message {
  let line = #"{"jsonrpc":"2.0","id":9,"method":"\#(method)","params":\#(params)}"#
  return try await Wire.decode(Endpoint.terminal(getpid()).exchange(line, session: session))
}
