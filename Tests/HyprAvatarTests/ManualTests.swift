import Foundation
import HyprAvatarControl
import Testing

private let root = URL(filePath: #filePath).deletingLastPathComponent()
  .appending(path: "../..").standardized

/// The shell examples of the manual name fields and values that exist.
@Test(arguments: ["Docs", "site/docs/en"])
func everyExampleOfTheManualIsAValidCommand(_ docs: String) throws {
  let manual = try String(
    contentsOf: root.appending(path: docs + "/HyprAvatar.md"), encoding: .utf8)
  let examples = manual.matches(of: /(?m)^hyprmacctl avatar ((?:'[^']*'|"[^"\n]*"|[^'"\n])+)$/)
  #expect(examples.count > 30)
  for example in examples {
    let words = example.1.matches(of: /'([^']*)'|"([^"]*)"|(\S+)/).map {
      String($0.1 ?? $0.2 ?? $0.3 ?? "").replacing("$PWD", with: "/tmp")
    }
    let parts =
      AvatarCommand(rawValue: "avatar." + words.prefix(2).joined(separator: ".")) == nil ? 1 : 2
    let command = "avatar." + words.prefix(parts).joined(separator: ".")
    #expect(throws: Never.self, "\(example.0)") {
      try AvatarCommand.validated([command] + words.dropFirst(parts))
    }
  }
}
