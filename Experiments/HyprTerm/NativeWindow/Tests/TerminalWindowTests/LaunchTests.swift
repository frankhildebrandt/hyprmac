import TerminalWindow
import Testing

@Test func unknownOrIncompleteSmokeArgumentsNeverLaunchAShell() {
  #expect(Launch(arguments: []) == .interactive)
  #expect(Launch(arguments: ["--smoke"]) == .smoke)
  #expect(Launch(arguments: ["--smok"]) == nil)
  #expect(Launch(arguments: ["--smoke", "command"]) == nil)
  #expect(Launch(arguments: ["-c", "command"]) == nil)
}
