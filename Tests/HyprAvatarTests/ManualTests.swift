import Foundation
import HyprAvatarControl
import Testing

@testable import HyprAvatarApp

private let root = URL(filePath: #filePath).deletingLastPathComponent()
  .appending(path: "../..").standardized

/// What the shell makes of the two forms that the manual uses.
private func expanded(_ word: String) throws -> String {
  guard let file = word.wholeMatch(of: /\$\(cat (.+)\)/)?.1 else {
    return word.replacing("$PWD", with: "/tmp")
  }
  return try String(contentsOf: root.appending(path: String(file)), encoding: .utf8)
}

/// The shell examples of the manuals name fields and values that exist.
@Test(arguments: ["Docs", "site/docs/en"], ["HyprAvatar.md", "AvatarTalks.md"])
func everyExampleOfTheManualIsAValidCommand(_ docs: String, _ chapter: String) throws {
  let manual = try String(
    contentsOf: root.appending(path: docs + "/" + chapter), encoding: .utf8)
  let examples = manual.matches(of: /(?m)^hyprmacctl avatar ((?:'[^']*'|"[^"\n]*"|[^'"\n])+)$/)
  #expect(examples.count > 15)
  for example in examples {
    let words = try example.1.matches(of: /'([^']*)'|"([^"]*)"|(\S+)/).map {
      try expanded(String($0.1 ?? $0.2 ?? $0.3 ?? ""))
    }
    let parts =
      AvatarCommand(rawValue: "avatar." + words.prefix(2).joined(separator: ".")) == nil ? 1 : 2
    let command = "avatar." + words.prefix(parts).joined(separator: ".")
    #expect(throws: Never.self, "\(example.0)") {
      try AvatarCommand.validated([command] + words.dropFirst(parts))
    }
  }
}

/// Every slide appears without a problem.
@MainActor @Test(arguments: ["avatar-show.json", "avatar-talk.md", "avatar-status.json"])
func theExampleTalksRunToTheirEnd(_ name: String) throws {
  let file = root.appending(path: "Examples/" + name).path
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  var reply = try fixture.runtime.execute(["avatar.deck.open", #"{"file":"\#(file)"}"#])
  while reply["slide"] as? Int != reply["of"] as? Int {
    #expect(reply["problems"] == nil)
    reply = try fixture.runtime.execute(["avatar.deck.go", "next"])
  }
  #expect(reply["problems"] == nil)
}
