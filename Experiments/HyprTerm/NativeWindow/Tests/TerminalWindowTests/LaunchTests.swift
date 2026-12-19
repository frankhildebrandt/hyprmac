import Foundation
import TerminalWindow
import Testing

private let builtApp = ProcessInfo.processInfo.environment["HYPRTERM_TEST_APP"]

@Test(.enabled(if: builtApp != nil))
func theInstalledWindowLaunchesAsAForegroundApplication() throws {
  let path = try #require(builtApp)
  let app = try #require(Bundle(path: path))
  #expect(app.bundleIdentifier == "de.frankhildebrandt.HyprTerm.experiment")
  #expect(app.object(forInfoDictionaryKey: "LSUIElement") as? Bool != true)
  #expect(app.object(forInfoDictionaryKey: "LSBackgroundOnly") as? Bool != true)
}

@Test func unknownOrIncompleteSmokeArgumentsNeverLaunchAShell() {
  #expect(Launch(arguments: []) == .interactive)
  #expect(Launch(arguments: ["--smoke"]) == .smoke)
  #expect(Launch(arguments: ["--smok"]) == nil)
  #expect(Launch(arguments: ["--smoke", "command"]) == nil)
  #expect(Launch(arguments: ["-c", "command"]) == nil)
}

@Test func theInteractiveShellStartsAtHomeWithoutACommandOrInheritedSecrets() {
  let home = URL(filePath: "/Users/guest fixture")
  let shell = PTYProgram.shell(home: home)
  #expect(shell.arguments == ["/bin/zsh", "-f", "-i"])
  #expect(shell.directory == home)
  #expect(shell.environment.contains("HOME=/Users/guest fixture"))
  #expect(shell.environment.contains("LANG=en_US.UTF-8"))
  #expect(shell.environment.contains("TERM=xterm-256color"))
  #expect(
    shell.environment.allSatisfy {
      ["HOME", "SHELL", "LANG", "TERM", "COLORTERM", "PATH"].contains(
        String($0.prefix { $0 != "=" }))
    })
}

@Test func onlyTheInteractiveTerminalRequestsKeyRepeat() {
  #expect(Launch.interactive.inputDefaults == ["ApplePressAndHoldEnabled": false])
  #expect(Launch.smoke.inputDefaults.isEmpty)
}
