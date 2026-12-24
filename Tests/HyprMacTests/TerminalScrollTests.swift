import HyprIPC
import Testing

@testable import HyprMacKit

@Test func theFocusedTerminalCanScrollThroughHistoryViaCLIAndMCP() throws {
  for amount in ["top", "bottom", "-30", "1", "10000"] {
    let line = try Client.request(["terminal", "scroll", amount])
    let request = try Wire.decode(line)
    #expect(request["method"] as? String == "terminal.scroll")
    #expect(request["params"] as? [String: String] == ["rows": amount])
    let call = try mcpCall("terminal_scroll", ["rows": amount])
    #expect(call.args == [["terminal.scroll", amount]])
  }
  for amount in ["", "0", "1.5", "before", "10001", "-10001", "-9223372036854775808"] {
    #expect(throws: CommandError.self) { try Client.request(["terminal.scroll", amount]) }
  }
  #expect(TerminalLaunch.requiresFocus("terminal.scroll"))
}
