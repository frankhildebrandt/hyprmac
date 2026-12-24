import Foundation
import HyprIPC
import Testing

/// JSON has no infinite numbers. The caller still needs an answer instead of a closed connection.
@Test(arguments: [false, true])
func aResultThatJSONCannotHoldIsReportedAsAnError(mcp: Bool) throws {
  let request =
    mcp
    ? #"{"jsonrpc":"2.0","id":7,"method":"tools/call","params":{"name":"app_status"}}"#
    : #"{"jsonrpc":"2.0","id":7,"method":"app.status"}"#
  let line = Wire.reply(request, commands: [Action("app.status", [], "Status")], mcp: mcp) { _ in
    ["ratio": Double.infinity]
  }
  let reply = try Wire.decode(#require(line))
  #expect(reply["id"] as? Int == 7)
  #expect(reply["result"] == nil)
  let error = try #require(reply["error"] as? Message)
  #expect(error["code"] as? Int == -32000)
  #expect(error["message"] as? String == "Expected values that JSON can hold")
}
