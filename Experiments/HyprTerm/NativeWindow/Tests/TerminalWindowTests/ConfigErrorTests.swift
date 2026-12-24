import Foundation
import TerminalWindow
import Testing

extension ToolSettingsTests {
  @Test(arguments: [
    ("option('background_opacity' 0.5)", "2: ')' expected"),
    (
      "option('background_opacity', 2)",
      "2: Invalid HyprTerm appearance value for background_opacity"
    ),
    ("option('gap', 8)", "2: Unknown option"),
    ("option('language', 'xx')", "2: Invalid language (expected de, en, fr, es or it)"),
    ("option('link_target', 'tab')", "2: Expected new_window, new_tab or window: and a name"),
    ("shader('aurora', { speed = 99 })", "2: Invalid or repeated shader options"),
    ("project('repo', { background_opacity = 1 })", "2: Invalid or repeated project rule"),
    ("project('/A', { gap = 1 })", "2: Invalid project shader option"),
    ("tool('x', { program = 'ls -l' })", "2: Invalid tool"),
    ("tool('x', { program = 1 })", "2: Invalid declaration"),
    ("tool('stats', { program = 'top' })", "2: Repeated tool name"),
    ("bind('w', 'app.close_terminal')", "2: Invalid shortcut"),
    ("bind('cmd+1', 'app.close_terminal')", "2: Expected cmd and a letter"),
    ("bind('cmd+w', 'app.quit')", "2: Expected a HyprTerm action"),
    ("bind('cmd+b', 'terminal.copy')", "2: Repeated shortcut"),
    ("bind('cmd+j', 'app.open_terminal_tool', 'notes')", "2: Expected the name of a tool"),
    ("bind('cmd+j', 'app.open_terminal_tool', 'stats')", "2: Repeated action"),
  ])
  func aRejectedConfigurationNamesItsLineAndReason(_ mistake: String, message: String) throws {
    let settings = try read(
      """
      tool('stats', { program = 'btop' }) bind('cmd+b', 'app.open_terminal_tool', 'stats')
      \(mistake)
      """)
    #expect(settings.configError == "config.lua:" + message)
    #expect(settings.tools.isEmpty)
  }

  @Test(arguments: ["{'a', 2}", "{'a', nil, 'b'}", "{x = 'a'}", "{[1.5] = 'a'}", "'a'"])
  func theArgumentsOfAToolMustBeADenseListOfTexts(_ args: String) throws {
    #expect(try read("tool('x', { program = 'a', args = \(args) })").configError != nil)
  }

  /// The message appears on screen, and a configuration can hold private names and paths.
  @Test func aRejectedConfigurationNeverRepeatsItsValues() throws {
    let secret = "Secret42"
    for source in [
      "option('\(secret)', 1)", "option('font_family', '\(secret)')",
      "option('link_target', '\(secret)')", "option('language', '\(secret)')",
      "shader('\(secret)', { speed = 1 })", "shader('aurora', { \(secret) = 1 })",
      "project('\(secret)', { background_opacity = 1 })", "tool('\(secret) x', { program = 'a' })",
      "tool('x', { program = './\(secret)' })", "bind('\(secret)', 'terminal.copy')",
      "bind('cmd+c', '\(secret)')", "bind('cmd+c', 'app.open_terminal_tool', '\(secret)')",
    ] {
      let message = try #require(try read(source).configError, "\(source)")
      #expect(message.hasPrefix("config.lua:1: "))
      #expect(!message.contains(secret), "\(source)")
    }
  }

  /// Reading a named pipe would wait forever and keep every later window from opening.
  @Test func onlyARegularFileIsRead() throws {
    #expect(WindowSettings(config: .temporaryDirectory).configError == "Expected a regular file")
  }

  @Test func aMissingOrValidConfigurationIsNoError() throws {
    let missing = URL.temporaryDirectory.appending(path: UUID().uuidString)
    #expect(WindowSettings(config: missing).configError == nil)
    #expect(try read("option('language', 'de')").configError == nil)
  }

  /// People keep their settings in a repository and link to them.
  @Test func aLinkedConfigurationIsReadLikeAFile() throws {
    let file = URL.temporaryDirectory.appending(path: UUID().uuidString)
    let link = URL.temporaryDirectory.appending(path: UUID().uuidString)
    defer { for url in [file, link] { try? FileManager.default.removeItem(at: url) } }
    try "bind('cmd+w', 'app.close_terminal')".write(to: file, atomically: true, encoding: .utf8)
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: file)
    #expect(WindowSettings(config: link).closeKey == "w")
  }
}

@Test func eachConfigurationErrorIsShownOnceUntilItIsGone() {
  var notice = ConfigNotice()
  let steps: [(String?, String?)] = [
    (nil, nil), ("1: a", "1: a"), ("1: a", nil), ("2: b", "2: b"), (nil, nil), ("2: b", "2: b"),
  ]
  for (error, shown) in steps { #expect(notice.next(error) == shown) }
}
