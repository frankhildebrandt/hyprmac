import CoreGraphics
import Foundation
import HyprAvatarControl
import HyprIPC
import ImageIO
import Testing

@testable import HyprAvatarApp

@MainActor private struct Talk {
  let fixture: RuntimeFixture

  init() throws {
    fixture = try RuntimeFixture()
    try fixture.runtime.start()
  }

  var display: Display? { fixture.shown.last?.display }
  @discardableResult func open(_ json: String) throws -> Message {
    try fixture.runtime.execute(["avatar.deck.open", json])
  }
  @discardableResult func go(_ slide: String) throws -> Message {
    try fixture.runtime.execute(["avatar.deck.go", slide])
  }
  func pdf(pages: Int) throws -> String {
    let file = fixture.environment.root.appending(path: "work/talk.pdf")
    try FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    var box = CGRect(x: 0, y: 0, width: 320, height: 180)
    let context = try #require(CGContext(file as CFURL, mediaBox: &box, nil))
    for page in 1...pages {
      context.beginPDFPage(nil)
      context.setFillColor(red: Double(page) / 10, green: 0, blue: 0, alpha: 1)
      context.fill(box.insetBy(dx: 20, dy: 20))
      context.endPDFPage()
    }
    context.closePDF()
    return try Wire.encode(["file": file.path])
  }
}

private let agenda =
  #"{"slides":[{"card":{"title":"Hello"},"notes":"Greet"},{"card":{"items":["a","b","c"]},"shown":1,"notes":"Explain"},{"card":{"title":"Bye"},"transition":"wipe"}],"size":"large","side":"left"}"#

@MainActor @Test func aDeckRevealsItsEntriesBeforeTheNextSlide() throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  let first = try talk.open(agenda)
  #expect(first["slide"] as? Int == 1 && first["of"] as? Int == 3)
  #expect(first["notes"] as? String == "Greet")
  #expect(talk.display?.card?.title == "Hello" && talk.display?.size == .large)
  #expect(talk.display?.side == .left)
  #expect(try talk.go("next")["notes"] as? String == "Explain")
  var seen: [[Int]] = []
  for _ in 1...3 {
    seen.append([talk.display?.shown ?? 0, talk.display?.focus ?? 0])
    try talk.go("next")
  }
  #expect(seen == [[1, 0], [2, 2], [3, 3]])
  #expect(talk.display?.card?.title == "Bye" && talk.display?.transition == .wipe)
  #expect(try talk.go("next")["slide"] as? Int == 3)
  #expect(try talk.go("previous")["slide"] as? Int == 2)
  #expect(talk.display?.shown == 3 && talk.display?.size == .large)
  try talk.go("2")
  #expect(talk.display?.shown == 1)
  try talk.go("last")
  #expect(try talk.go("first")["slide"] as? Int == 1)
}

@MainActor @Test func aSlideWithoutContentContinuesThePreviousOne() throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  try talk.open(
    #"{"slides":[{"card":{"title":"Map"}},{"point":{"x":0.2,"y":0.3},"zoom":2},{"card":{"title":"End"}}]}"#
  )
  try talk.go("next")
  #expect(talk.display?.card?.title == "Map" && talk.display?.zoom == 2)
  try talk.go("next")
  #expect(talk.display?.zoom == 1 && talk.display?.point == nil)
}

@MainActor @Test func aSlideCanDirectTheStageWithoutADisplay() throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  try talk.open(
    #"{"slides":[{"seconds":2,"commands":[["avatar.light","night"]]},{"card":{"title":"Map"}},{"gesture":"nod"},{"blank":true},{"effect":"snow"},{"card":{"title":"End"}}]}"#
  )
  var titles = [talk.display?.card?.title]
  #expect(talk.fixture.shown.last?.light == "night")
  for _ in 1...5 {
    try talk.go("next")
    titles.append(talk.display?.card?.title)
  }
  #expect(titles == [nil, "Map", "Map", nil, nil, "End"])
}

@MainActor @Test func everyCutOfATalkHasItsOwnNumber() throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  try talk.open(
    #"{"slides":[{"card":{"title":"a","items":["1","2"]},"shown":1,"cut":true},{"card":{"title":"b"}},{"blank":true,"cut":true}]}"#
  )
  var cuts = [talk.fixture.shown.last?.cut]
  for _ in 1...3 {
    try talk.go("next")
    cuts.append(talk.fixture.shown.last?.cut)
  }
  #expect(cuts == [1, 1, 1, 2])
}

@Test(arguments: [
  #"{"slides":[{"zoom":2}]}"#, #"{"slides":[{}]}"#, #"{"slides":[{"blank":false}]}"#,
  #"{"slides":[{"card":{"title":"a"},"blank":true}]}"#,
  #"{"slides":[{"card":{"title":"a"}},{"blank":true},{"zoom":2}]}"#,
])
func aSlideThatChangesNothingOrAMissingDisplayIsRejected(_ json: String) {
  #expect(throws: CommandError.self) { try AvatarCommand.validated(["avatar.deck.open", json]) }
}

@MainActor @Test func thePagesOfADocumentBecomeSharpSlides() throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  let reply = try talk.open(talk.pdf(pages: 3))
  #expect(reply["of"] as? Int == 3 && reply["notes"] == nil)
  let first = try #require(talk.display?.source)
  let file = talk.fixture.environment.root.appending(path: String(first.dropFirst()))
  let source = try #require(CGImageSourceCreateWithURL(file as CFURL, nil))
  let image = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
  #expect(image.width == 2560 && image.height == 1440)
  try talk.go("next")
  #expect(talk.display?.source != first)
}

@MainActor @Test func anInterludeDoesNotLoseThePlaceInTheDeck() throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  try talk.open(agenda)
  try talk.go("2")
  try talk.fixture.runtime.execute(["avatar.display.set", #"{"card":{"title":"Aside"}}"#])
  #expect(talk.display?.size == .large)
  try talk.go("next")
  #expect(talk.display?.shown == 2)
  try talk.fixture.runtime.execute(["avatar.display.remove"])
  try talk.go("next")
  #expect(talk.display?.shown == 3)
}

/// A client asks again if a long document takes its time.
@MainActor @Test func aDocumentIsDrawnOnlyOnce() throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  let document = try talk.pdf(pages: 2)
  try talk.open(document)
  let source = try #require(talk.display?.source)
  let page = talk.fixture.environment.root.appending(path: source)
  try Data("drawn".utf8).write(to: page)
  try talk.open(document)
  #expect(talk.display?.source == source)
  #expect(try Data(contentsOf: page) == Data("drawn".utf8))
}

@MainActor @Test func theDeckIsBackAfterARestartWithItsPictures() throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  try talk.open(talk.pdf(pages: 3))
  try talk.go("2")
  talk.fixture.restart()
  try talk.fixture.runtime.start()
  #expect(try talk.go("next")["slide"] as? Int == 3)
  let slides = talk.fixture.environment.root.appending(path: "slides")
  #expect(try FileManager.default.contentsOfDirectory(atPath: slides.path).count == 3)
  talk.fixture.runtime.stop()
  try FileManager.default.removeItem(at: slides)
  talk.fixture.restart()
  try talk.fixture.runtime.start()
  #expect(talk.display == nil)
  #expect(throws: CommandError.self) { try talk.go("next") }
}

@MainActor @Test func aSlideStartsItsShowOnceWhenItAppears() throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  try talk.open(
    #"{"slides":[{"card":{"title":"Hi"},"gesture":"wave"},{"card":{"items":["a","b"]},"shown":1,"effect":"confetti"}]}"#
  )
  var state: StageState? { talk.fixture.shown.last }
  #expect(state?.avatar.gesture?.name == .wave && state?.effect == nil)
  try talk.go("next")
  #expect(state?.effect?.name == .confetti && state?.effect?.serial == 1)
  try talk.go("next")
  #expect(state?.effect?.serial == 1 && state?.avatar.gesture?.serial == 1)
  try talk.go("first")
  #expect(state?.avatar.gesture?.serial == 2)
}

@MainActor @Test func aDeckCanSpeakAndTurnItsOwnPages() async throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  var place: Message? { talk.fixture.shown.last?.deck?.summary }
  let reply = try talk.open(
    #"{"autoplay":true,"slides":[{"card":{"title":"a"},"say":"Hallo zusammen.","seconds":0.5},{"card":{"items":["b","c"]},"shown":1,"seconds":1},{"card":{"title":"d"}}]}"#
  )
  #expect(reply["playing"] as? Bool == true)
  #expect(talk.fixture.shown.last?.speech?.phrases.first?.text == "Hallo zusammen.")
  #expect(await eventually { place?["slide"] as? Int == 3 && place?["last"] as? Bool == true })
  let steps = talk.fixture.shown.compactMap { $0.deck?.summary["slide"] as? Int }
  #expect(steps == steps.sorted() && steps.contains(2))
}

@MainActor @Test func aPausedDeckWaitsUntilItPlaysAgain() throws {
  let clock = FilmClock()
  let director = try director(clock)
  var place: Message? { director.state.deck?.summary }
  _ = director.begin(
    try DeckPlan(#"{"autoplay":true,"slides":[{"card":{"title":"a"}},{"card":{"title":"b"}}]}"#)
      .deck(pages: [], side: .right) { $0 })
  _ = try director.go("pause")
  #expect(!clock.step() && place?["slide"] as? Int == 1 && place?["playing"] == nil)
  _ = try director.go("play")
  #expect(place?["playing"] as? Bool == true)
  #expect(clock.step() && place?["slide"] as? Int == 2)
}

@MainActor @Test func aSlideDirectsTheWholeStage() throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  try talk.fixture.install("lamp")
  try talk.open(
    #"{"slides":[{"card":{"title":"a"}},{"card":{"title":"b"},"commands":[["avatar_light","stage"],["avatar.move",-1.5,0],["avatar.camera","half"],["avatar.prop.set",{"id":"lamp","x":1}]]},{"card":{"title":"c"},"commands":[["avatar.prop.remove","chair"],["avatar.light","day"]]}]}"#
  )
  var state: StageState? { talk.fixture.shown.last }
  #expect(state?.light == "holodeck")
  try talk.go("next")
  #expect(state?.light == "stage" && state?.avatar.x == -1.5 && state?.camera == .half)
  #expect(state?.props.map(\.id) == ["lamp"])
  let reply = try talk.go("next")
  #expect(state?.light == "day" && reply["slide"] as? Int == 3)
  #expect((reply["problems"] as? [String])?.first?.contains("chair") == true)
}

@Test(arguments: [
  #"["avatar.light"]"#, #"["avatar.quit"]"#, #"["avatar.deck.go","next"]"#, #"["avatar.dance"]"#,
  #"["avatar.gesture","fly"]"#, #""avatar.light""#, #"["avatar.light",null]"#,
])
func aSlideOnlyTakesCommandsForTheStage(_ command: String) {
  let error = #expect(throws: CommandError.self) {
    try DeckPlan(
      #"{"slides":[{"card":{"title":"a"}},{"card":{"title":"b"},"commands":[\#(command)]}]}"#)
  }
  #expect(error?.message.hasPrefix("In slide 2") == true, "\(error?.message ?? "")")
}

@MainActor @Test func closingTheDeckTakesTheDisplayAway() throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  try talk.open(agenda)
  try talk.fixture.runtime.execute(["avatar.deck.close"])
  #expect(talk.display == nil)
  #expect(throws: CommandError.self) { try talk.go("next") }
}

@MainActor @Test func theStatusNamesThePlaceInTheDeckButNotEverySlide() throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  try talk.open(agenda)
  let scene = try #require(talk.fixture.runtime.execute(["avatar.status"])["scene"] as? Message)
  let deck = try #require(scene["deck"] as? Message)
  #expect(deck["slide"] as? Int == 1 && deck["of"] as? Int == 3 && deck["slides"] == nil)
}

@Test(arguments: [
  ("{}", "file or slides"), (#"{"file":"talk.pdf"}"#, "absolute"), (#"{"slides":[]}"#, "slides"),
  (#"{"file":"/a.pdf","slides":[{"card":{"title":"a"}}]}"#, "either"),
  (#"{"slides":[{"zoom":2}]}"#, "slide 1"),
  (#"{"slides":[{"card":{"title":"a"}},{"card":{}}]}"#, "slide 2"),
  (#"{"slides":[{"card":{"title":"a"},"notes":7}]}"#, "notes"),
  (#"{"slides":[{"card":{"title":"a"},"effect":"rain"}]}"#, "confetti"),
  (#"{"slides":[{"card":{"title":"a"}}],"size":"huge"}"#, "normal, large, cinema"),
  (#"{"slides":[{"card":{"title":"a"}}],"speed":1}"#, "speed"),
  (#"{"file":"/a.pdf","autoplay":1}"#, "autoplay"),
])
func aFaultyDeckNamesItsFault(_ json: String, _ reason: String) {
  let error = #expect(throws: CommandError.self) {
    try AvatarCommand.validated(["avatar.deck.open", json])
  }
  #expect(error?.message.contains(reason) == true, "\(error?.message ?? "")")
}

@Test func aSlideIsNamedByItsNumberOrItsDirection() throws {
  for slide in ["next", "previous", "first", "last", "play", "pause", "1", "200"] {
    #expect(try AvatarCommand.validated(["avatar.deck.go", slide]) == .goDeck)
  }
  for slide in ["0", "-1", "forward", "1.5", ""] {
    #expect(throws: CommandError.self) { try AvatarCommand.validated(["avatar.deck.go", slide]) }
  }
}

@Test func aLoopBeginsAgainAfterTheLastSlide() throws {
  let slides = #""slides":[{"card":{"title":"a"}},{"card":{"title":"b"}}]"#
  var deck = try DeckPlan(#"{"autoplay":true,"loop":true,\#(slides)}"#)
    .deck(pages: [], side: .right) { $0 }
  try deck.go("next")
  #expect(deck.isPlaying && deck.summary["slide"] as? Int == 2)
  try deck.go("next")
  #expect(deck.isPlaying && deck.summary["slide"] as? Int == 1)
}

@Test func playAtTheEndStartsTheTalkOver() throws {
  var deck = try DeckPlan(#"{"slides":[{"card":{"title":"a"}},{"card":{"title":"b"}}]}"#)
    .deck(pages: [], side: .right) { $0 }
  try deck.go("last")
  try deck.go("play")
  #expect(deck.isPlaying && deck.summary["slide"] as? Int == 1)
}

@MainActor @Test func theWordsOfANewSlideReplaceTheOnesThatAreStillSpoken() throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  var speech: Speech? { talk.fixture.shown.last?.speech }
  try talk.open(
    #"{"slides":[{"card":{"title":"a"},"say":"Eins."},{"card":{"title":"b"},"say":"Zwei."},{"card":{"title":"c"}}]}"#
  )
  let first = speech?.serial
  try talk.go("next")
  #expect(speech?.phrases.first?.text == "Zwei." && speech?.serial != first)
  try talk.go("next")
  #expect(speech == nil)
}

@MainActor @Test func aSlideThatContinuesAListKeepsItComplete() throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  try talk.open(
    #"{"slides":[{"card":{"items":["a","b"]},"shown":1},{"zoom":2,"point":{"x":0.5,"y":0.8}}]}"#)
  try talk.go("next")
  #expect(try talk.go("next")["slide"] as? Int == 2)
  #expect(talk.display?.shown == nil && talk.display?.point != nil)
}

@MainActor @Test func aTalkThatOpensAgainStartsItsShowAgain() throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  var waves: Int? { talk.fixture.shown.last?.avatar.gesture?.serial }
  let slides = #"{"loop":true,"slides":[{"card":{"title":"a"},"gesture":"wave"}]}"#
  for _ in 1...2 { try talk.open(slides) }
  #expect(waves == 2)
  try talk.go("next")
  #expect(waves == 3)
  try talk.go("previous")
  #expect(waves == 3)
}

@Test func theTimeOfTheWholeTalkDoesNotCutOffACountdown() throws {
  let plan = try DeckPlan(
    #"{"seconds":6,"slides":[{"card":{"timer":{"seconds":60}}},{"card":{"title":"b"}},{"card":{"timer":{"seconds":60}},"seconds":2}]}"#
  )
  var deck = try plan.deck(pages: [], side: .right) { $0 }
  var durations = [deck.duration()]
  for _ in 1...2 {
    try deck.go("next")
    durations.append(deck.duration())
  }
  #expect(durations == [64, 6, 7])
}

@Test func aSlideNeedsWordsToSay() {
  let error = #expect(throws: CommandError.self) {
    try DeckPlan(#"{"slides":[{"card":{"title":"a"},"say":" \n"}]}"#)
  }
  #expect(error?.message == "In slide 1 (a): Expected words in say")
}

@MainActor @Test func aSlideKeepsItsOwnSizeAndSideToItself() throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  try talk.open(
    #"{"side":"right","slides":[{"card":{"title":"a"},"size":"cinema","side":"left"},{"zoom":2},{"card":{"title":"b"}}]}"#
  )
  try talk.go("next")
  #expect(talk.display?.size == .cinema && talk.display?.side == .left)
  try talk.go("next")
  #expect(talk.display?.size == .large && talk.display?.side == .right)
}

@MainActor @Test func aTalkNamesWhatWillNotWorkBeforeItBegins() throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  try talk.fixture.install("lamp")
  let problems =
    try talk.open(
      #"{"slides":[{"card":{"title":"a"},"commands":[["avatar.prop.set",{"id":"lamp"}],["avatar.light","moon"]]},{"card":{"title":"b"},"commands":[["avatar.prop.set",{"id":"lamp","x":2}],["avatar.prop.remove","chair"]]}]}"#
    )["problems"] as? [String]
  #expect(problems?.count == 2)
  #expect(problems?.first?.hasPrefix("In slide 1: avatar.light: ") == true)
  #expect(problems?.last?.hasPrefix("In slide 2: avatar.prop.remove: ") == true)
  #expect(talk.fixture.shown.last?.props.first?.x == 1)
}

@MainActor @Test func aSlideCanShowAndRemoveNotices() async throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  var notices: [String] { talk.fixture.shown.last?.notices?.map(\.id) ?? [] }
  try talk.open(
    #"{"slides":[{"card":{"title":"a"}},{"card":{"title":"b"},"commands":[["avatar.notice.set",{"id":"tea","title":"Tea","seconds":0}],["avatar.notice.set",{"id":"cake","title":"Cake","seconds":0.3}]]},{"card":{"title":"c"},"commands":[["avatar.notice.remove","tea"]]}]}"#
  )
  #expect(notices.isEmpty)
  try talk.go("next")
  #expect(notices == ["tea", "cake"])
  #expect(await eventually { notices == ["tea"] })
  try talk.go("next")
  #expect(notices.isEmpty)
}

@MainActor @Test func aTalkThatPlaysByItselfTellsItsLength() throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  let slides =
    #""seconds":4,"slides":[{"card":{"items":["a","b"]},"shown":1},{"card":{"timer":{"seconds":60}}}]"#
  #expect(try talk.open(#"{"autoplay":true,\#(slides)}"#)["seconds"] as? Double == 73)
  #expect(try talk.open("{\(slides)}")["seconds"] == nil)
}

@MainActor @Test func everySlideStartsItsOwnCountdown() async throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  var ends: Date? { talk.fixture.shown.last?.timer?.ends }
  try talk.open(
    #"{"slides":[{"card":{"text":"Übung 1","timer":{"seconds":300}}},{"zoom":2},{"card":{"text":"Übung 2","timer":{"seconds":300}}}]}"#
  )
  let first = try #require(ends)
  try await Task.sleep(for: .milliseconds(20))
  try talk.go("next")
  #expect(ends == first)
  try talk.go("next")
  #expect(try #require(ends) > first)
}

/// Whether a notice is still there depends on the time that the talk takes.
@MainActor @Test func theRehearsalDoesNotJudgeNoticesThatMayBeOver() throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  let others = (1...4).map { #"["avatar.notice.set",{"title":"\#($0)","seconds":1}]"# }
  let reply = try talk.open(
    #"{"slides":[{"card":{"title":"a"},"commands":[["avatar.notice.set",{"id":"a","title":"a"}],\#(others.joined(separator: ","))]},{"card":{"title":"b"},"commands":[["avatar.notice.remove","a"]]}]}"#
  )
  #expect(reply["problems"] == nil)
}

@MainActor @Test func aTalkCanBeginInTheMiddleAndTellsItsStep() throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  let slides = String(agenda.dropLast()) + #","slide":2}"#
  let place = try talk.open(slides)
  #expect(place["slide"] as? Int == 2 && place["notes"] as? String == "Explain")
  #expect(place["step"] as? Int == 1 && place["steps"] as? Int == 3)
  #expect(place["last"] == nil)
  #expect(try talk.go("next")["step"] as? Int == 2)
  #expect(try talk.go("previous")["slide"] as? Int == 2)
  #expect(try talk.go("last")["last"] as? Bool == true)
  let first = try talk.go("first")
  #expect(first["slide"] as? Int == 1 && first["step"] == nil && first["steps"] == nil)
}

@MainActor @Test(arguments: ["0", "4", "1.5", "\"last\""])
func aTalkWithoutTheNamedSlideDoesNotBegin(_ slide: String) throws {
  let talk = try Talk()
  defer { talk.fixture.close() }
  #expect(throws: CommandError.self) {
    try talk.open(String(agenda.dropLast()) + #","slide":\#(slide)}"#)
  }
  #expect(talk.display == nil)
}
