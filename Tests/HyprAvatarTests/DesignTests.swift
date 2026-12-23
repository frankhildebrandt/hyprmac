import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private func manifest(_ design: String, _ more: String = "") throws -> AddonManifest {
  try AddonManifest(
    #"{"format":1,"id":"acme","name":"Acme","kind":"design","prompt":"The look of Acme"\#(more),"design":\#(design)}"#
  )
}

@Test func aDesignOnlyNeedsItsColours() throws {
  let design = try #require(try manifest(##"{"colors":["#e30613"]}"##).design)
  #expect(design.colors == ["#e30613"] && design.background == ["#ffffff"] && design.files.isEmpty)
}

@Test func aDesignNamesItsFiles() throws {
  let design = try #require(
    try manifest(
      ##"{"colors":["#e30613","#003366"],"background":["#101820","#203040"],"ink":"#ffffff","soft":"#aabbcc","logo":"img/logo.svg","font":"Avenir Next","boldFont":"fonts/Acme.woff2","footer":"Acme AG"}"##
    ).design)
  #expect(design.files == ["img/logo.svg", "fonts/Acme.woff2"])
  let placed = design.located { "/x/" + $0 }
  #expect(placed.logo == "/x/img/logo.svg" && placed.boldFont == "/x/fonts/Acme.woff2")
  #expect(placed.font == "Avenir Next" && placed.colors == design.colors)
}

@Test(arguments: [
  ("{}", "colors"), (#"{"colors":[]}"#, "colors"), (#"{"colors":["red"]}"#, "colors"),
  (##"{"colors":["#e30613"],"background":["#fff"]}"##, "background"),
  (##"{"colors":["#e30613"],"logo":"../logo.svg"}"##, "logo"),
  (##"{"colors":["#e30613"],"logo":"logo.pdf"}"##, "logo"),
  (##"{"colors":["#e30613"],"boldFont":"Avenir Next"}"##, "boldFont"),
  (##"{"colors":["#e30613"],"font":"a\"b"}"##, "font"),
  (##"{"colors":["#e30613"],"accent":"#ffffff"}"##, "accent"),
])
func aFaultyDesignNamesTheField(_ design: String, _ field: String) {
  let error = #expect(throws: CommandError.self) { try manifest(design) }
  #expect(error?.message.contains(field) == true, "\(error?.message ?? "")")
}

@Test func onlyADesignHasOneAndItHasNoCode() {
  #expect(throws: CommandError.self) {
    try manifest(##"{"colors":["#e30613"]}"##, #","main":"main.js""#)
  }
  #expect(throws: CommandError.self) {
    try AddonManifest(
      ##"{"format":1,"id":"a","name":"a","kind":"prop","main":"main.js","prompt":"a","design":{"colors":["#e30613"]}}"##
    )
  }
}

@MainActor private struct Company {
  let fixture: RuntimeFixture
  var state: StageState { get throws { try #require(fixture.shown.last) } }

  init(_ config: String? = nil) throws {
    fixture = try RuntimeFixture(config: config)
    try fixture.runtime.start()
  }

  @discardableResult func run(_ args: String...) throws -> Message {
    try fixture.runtime.execute(args)
  }

  /// The logo is missing in the folder if there is no text for it.
  @discardableResult func install(
    _ color: String = "#e30613", logo: String? = "<svg/>", extra: [String: String] = [:]
  )
    throws -> Message
  {
    let manifest =
      ##"{"format":1,"id":"acme","name":"Acme","kind":"design","prompt":"The look of Acme","design":{"colors":["\##(color)"],"logo":"logo.svg"}}"##
    return try run(
      "avatar.addon.install",
      fixture.addon(
        "acme",
        files: ["main.js": "", "addon.json": manifest, "logo.svg": logo ?? ""].merging(extra) { $1 }
      ))
  }
}

/// It cannot run anything, so there is nothing to agree to.
@MainActor @Test func aDesignIsInstalledWithoutAQuestion() throws {
  let company = try Company()
  defer { company.fixture.close() }
  #expect(try company.install()["confirmationRequired"] as? Bool == false)
  #expect(try company.fixture.installed() == ["acme"] && company.fixture.questions.isEmpty)
}

@MainActor @Test func aDesignWithoutItsLogoIsRefused() throws {
  let company = try Company()
  defer { company.fixture.close() }
  let error = #expect(throws: CommandError.self) { try company.install(logo: nil) }
  #expect(error?.message.contains("logo.svg") == true)
}

@MainActor @Test func everyCardWearsTheChosenDesign() throws {
  let company = try Company()
  defer { company.fixture.close() }
  try company.install()
  try company.run("avatar.use", "acme")
  try company.run("avatar.display.set", #"{"card":{"title":"a"}}"#)
  var message = try company.state.message()
  let look = (message["display"] as? Message)?["design"] as? Message
  #expect(look?["colors"] as? [String] == ["#e30613"])
  #expect((look?["logo"] as? String)?.hasPrefix("/addons/acme/") == true)
  #expect(message["design"] as? String == "acme")
  let list = try company.run("avatar.addon.list")["addons"] as? [Message]
  #expect(list?.first?["onStage"] as? Bool == true)

  try company.run("avatar.use", "hologram")
  message = try company.state.message()
  #expect((message["display"] as? Message)?["design"] == nil && message["design"] == nil)
}

@MainActor @Test func aNewVersionAppearsAtOnceAndARemovedOneIsGone() throws {
  let company = try Company()
  defer { company.fixture.close() }
  try company.install()
  try company.run("avatar.use", "acme")
  try company.install("#003366")
  #expect(try company.state.design?.look.colors == ["#003366"])
  try company.run("avatar.addon.remove", "acme")
  #expect(try company.state.design == nil)
}

@MainActor @Test func aTalkBringsItsDesignAndTakesItAway() throws {
  let company = try Company()
  defer { company.fixture.close() }
  try company.install()
  let reply = try company.run(
    "avatar.deck.open",
    #"{"design":"acme","slides":[{"card":{"title":"a"}},{"card":{"title":"b"}}]}"#)
  #expect(reply["problems"] == nil)
  #expect(try company.state.design?.addon == "acme")
  try company.run("avatar.deck.go", "next")
  #expect(try company.state.design?.addon == "acme")
  try company.run("avatar.deck.close")
  #expect(try company.state.design == nil)
}

/// Otherwise a talk or a PDF would quietly appear in the wrong look.
@MainActor @Test(arguments: ["nobody", "wheel"]) func aTalkOnlyWearsADesign(_ id: String) throws {
  let company = try Company()
  defer { company.fixture.close() }
  try company.fixture.install("wheel")
  let deck = #"{"design":"\#(id)","slides":[{"card":{"title":"a"}}]}"#
  let file = company.fixture.environment.root.path + "/a.pdf"
  for command in [
    ["avatar.deck.open", deck],
    ["avatar.film.export", #"{"file":"\#(file)","deck":\#(deck)}"#],
  ] {
    let error = #expect(throws: CommandError.self) { try company.fixture.runtime.execute(command) }
    #expect(error?.message.contains(id) == true)
  }
}

@MainActor @Test func aPDFTellsWhichCommandsOfItsSlidesFail() throws {
  let company = try Company()
  defer { company.fixture.close() }
  let reply = try company.run(
    "avatar.film.export",
    #"{"file":"\#(company.fixture.environment.root.path)/a.pdf","deck":{"slides":[{"card":{"title":"a"},"commands":[["avatar.use","nobody"]]}]}}"#
  )
  #expect(reply["pages"] as? Int == 1 && reply["seconds"] == nil)
  #expect((reply["problems"] as? [String])?.first?.contains("nobody") == true)
}

/// Nobody has agreed to anything else in the folder.
@MainActor @Test func onlyTheNamedFilesOfADesignAreInstalled() throws {
  let company = try Company()
  defer { company.fixture.close() }
  try company.install(extra: ["other.js": "alert()", "old/logo.svg": "<svg/>"])
  let folder = company.fixture.environment.root.appending(path: "work/acme")
  #expect(try AddonFolder(folder).files.sorted() == ["addon.json", "logo.svg"])
}

/// WebKit does not hand out a picture that contains such a logo.
@MainActor @Test func aLogoWithForeignContentIsRefused() throws {
  let company = try Company()
  defer { company.fixture.close() }
  let error = #expect(throws: CommandError.self) {
    try company.install(logo: "<svg><foreignObject/></svg>")
  }
  #expect(error?.message.contains("logo.svg") == true)
}

@MainActor @Test func theConfigurationChoosesTheUsualDesign() throws {
  let company = try Company()
  defer { company.fixture.close() }
  try company.install()
  try company.fixture.write(#"option("design", "acme")"#)
  try company.run("avatar.reload")
  try company.run("avatar.scene.reset")
  #expect(try company.state.design?.addon == "acme")
}

@MainActor @Test func thePagesOfATalkWearTheDesignOfTheirSlides() async throws {
  let company = try Company()
  defer { company.fixture.close() }
  try company.install()
  let slides =
    #"{"card":{"title":"a"}},{"card":{"title":"b"},"commands":[["avatar.use","hologram"]]}"#
  try company.run(
    "avatar.film.export",
    #"{"file":"\#(company.fixture.environment.root.path)/a.pdf","deck":{"design":"acme","slides":[\#(slides)]}}"#
  )
  #expect(await eventually { !company.fixture.shoots.isEmpty })
  let pages = company.fixture.shoots[0].talk.pages
  #expect(pages.map(\.design?.colors) == [["#e30613"], nil])
}

/// A reader sees the same card twice, because it looks different.
@MainActor @Test func theSameCardInAnotherDesignIsAPageOfItsOwn() throws {
  let company = try Company()
  defer { company.fixture.close() }
  try company.install()
  let card = #""card":{"title":"a","items":["1"]}"#
  let slides =
    #"{\#(card)},{\#(card),"commands":[["avatar.use","acme"]]},{"focus":1},{\#(card)}"#
  let reply = try company.run(
    "avatar.film.export",
    #"{"file":"\#(company.fixture.environment.root.path)/a.pdf","deck":{"slides":[\#(slides)]}}"#)
  #expect(reply["pages"] as? Int == 2)
}
