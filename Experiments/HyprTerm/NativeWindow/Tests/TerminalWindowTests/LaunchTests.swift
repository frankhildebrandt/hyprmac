import Foundation
import ImageIO
import TerminalWindow
import Testing

private let builtApp = ProcessInfo.processInfo.environment["HYPRTERM_TEST_APP"]

@Test(.enabled(if: builtApp != nil))
func theDockIconShipsWithTheAppAndHasRetinaArtwork() throws {
  let path = try #require(builtApp)
  let app = try #require(Bundle(path: path))
  let name = try #require(app.object(forInfoDictionaryKey: "CFBundleIconName") as? String)
  let file = try #require(app.object(forInfoDictionaryKey: "CFBundleIconFile") as? String)
  #expect(name == "AppIcon")
  #expect((file as NSString).deletingPathExtension == name)
  let catalog = try #require(app.url(forResource: "Assets", withExtension: "car"))
  #expect(try Data(contentsOf: catalog).count > 0)
  let icon = try #require(app.url(forResource: name, withExtension: "icns"))
  let source = try #require(CGImageSourceCreateWithURL(icon as CFURL, nil))
  let widths = (0..<CGImageSourceGetCount(source)).compactMap { index in
    let info = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [String: Any]
    return info?[kCGImagePropertyPixelWidth as String] as? Int
  }
  #expect(widths.contains(256))

  let inspect = Process()
  let output = Pipe()
  inspect.executableURL = URL(filePath: "/usr/bin/xcrun")
  inspect.arguments = ["assetutil", "--info", catalog.path]
  inspect.standardOutput = output
  try inspect.run()
  let data = output.fileHandleForReading.readDataToEndOfFile()
  inspect.waitUntilExit()
  try #require(inspect.terminationStatus == 0)
  let assets = try #require(JSONSerialization.jsonObject(with: data) as? [[String: Any]])
  #expect(
    assets.contains { item in
      item["Name"] as? String == name && item["PixelWidth"] as? Int == 1024
        && item["PixelHeight"] as? Int == 1024 && item["Scale"] as? Int == 2
    })
}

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
  let shell = PTYProgram.shell(home: home, loginShell: "/bin/zsh")
  #expect(shell.arguments == ["-zsh"])
  #expect(shell.directory == home)
  #expect(shell.environment.contains("HOME=/Users/guest fixture"))
  #expect(shell.environment.contains("LANG=en_US.UTF-8"))
  #expect(shell.environment.contains("TERM=xterm-256color"))
  #expect(
    shell.environment.allSatisfy {
      ["HOME", "SHELL", "USER", "LOGNAME", "LANG", "TERM", "COLORTERM", "PATH"].contains(
        String($0.prefix { $0 != "=" }))
    })
}

@Test func aDifferentAccountShellSetsBothTheExecutableAndShellVariable() {
  let shell = PTYProgram.shell(home: URL(filePath: "/Users/test"), loginShell: "/bin/bash")
  #expect(shell.executable == "/bin/bash")
  #expect(shell.arguments == ["-bash"])
  #expect(shell.environment.contains("SHELL=/bin/bash"))
}

@Test func shellAndUserComeFromTheMacOSAccount() throws {
  let account = try #require(getpwuid(getuid())?.pointee)
  let path = String(cString: account.pw_shell)
  let name = String(cString: account.pw_name)
  let program = PTYProgram.shell(home: URL(filePath: "/Users/test"))
  #expect(program.executable == path)
  #expect(program.environment.contains("SHELL=\(path)"))
  #expect(program.environment.contains("USER=\(name)"))
  #expect(program.environment.contains("LOGNAME=\(name)"))
}

@Test func onlyTheInteractiveTerminalRequestsKeyRepeat() {
  #expect(Launch.interactive.inputDefaults == ["ApplePressAndHoldEnabled": false])
  #expect(Launch.smoke.inputDefaults.isEmpty)
}
