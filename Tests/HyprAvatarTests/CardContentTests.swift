import CoreImage
import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private func card(_ json: String) throws -> Card {
  let patch = try DisplayPatch(#"{"card":\#(json)}"#)
  return try #require(try patch.applied(to: nil, sources: [], side: .right).card)
}

@Test func everyRowOfATableIsAnEntry() throws {
  let table = try card(
    #"{"table":{"columns":["Team","2025"],"rows":[["Nord","4,1"],["Süd","5,6"],["West"]]}}"#)
  #expect(table.entries == 3 && table.table?.columns == ["Team", "2025"])
  #expect(table.table?.rows.last == ["West", ""])
}

@Test func everyLineOfCodeIsAnEntry() throws {
  let code = try card(#"{"code":"let a = 1\n\n\tprint(a)\n"}"#)
  #expect(code.entries == 3 && code.code == "let a = 1\n\n  print(a)")
}

@Test(arguments: [
  (#"{"table":{"rows":[]}}"#, "rows"), (#"{"table":{"rows":[["a"],[1]]}}"#, "rows"),
  (#"{"table":{"columns":["a"],"rows":[["a","b"]]}}"#, "columns"),
  (#"{"table":{"rows":[["a"]]},"code":"x"}"#, "one of"), (#"{"code":"\n"}"#, "code"),
  (#"{"picture":"a.png","title":"a"}"#, "absolute path"), (#"{"picture":"/a.png"}"#, "at least"),
  (#"{"picture":"/a.png","qr":"b","title":"a"}"#, "either picture or qr"), (#"{"qr":""}"#, "qr"),
  (#"{"timer":{"seconds":0}}"#, "seconds"), (#"{"timer":{"minutes":5}}"#, "seconds"),
])
func faultyCardContentNamesItsFault(_ json: String, _ reason: String) {
  let error = #expect(throws: CommandError.self) { try card(json) }
  #expect(error?.message.contains(reason) == true, "\(error?.message ?? "")")
}

@MainActor @Test func aTimerRunsOnWhileTheRestOfTheStageChanges() throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  try fixture.runtime.execute([
    "avatar.display.set", #"{"card":{"title":"Pause","timer":{"seconds":300}}}"#,
  ])
  var ends: Date? { fixture.shown.last?.timer?.ends }
  let first = try #require(ends)
  #expect(abs(first.timeIntervalSinceNow - 300) < 5)
  let remaining = try fixture.shown.last?.message()["timer"] as? Message
  #expect(try #require(remaining?["remaining"] as? Double) <= 300)
  try fixture.runtime.execute(["avatar.gesture", "wave"])
  try fixture.runtime.execute(["avatar.display.set", #"{"side":"left"}"#])
  #expect(ends == first)
  fixture.restart()
  try fixture.runtime.start()
  #expect(ends == first)
  try fixture.runtime.execute(["avatar.display.remove"])
  #expect(ends == nil)
}

@MainActor @Test func theRoomPulsesWhenTheTimerIsOverAndTheNextOneStartsAgain() async throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  let timer = ["avatar.display.set", #"{"card":{"timer":{"seconds":1}}}"#]
  try fixture.runtime.execute(timer)
  let first = try #require(fixture.shown.last?.timer?.ends)
  #expect(await eventually { fixture.shown.last?.effect?.name == .pulse })
  #expect(first.timeIntervalSinceNow <= 0)
  try fixture.runtime.execute(["avatar.display.set", #"{"side":"left"}"#])
  #expect(fixture.shown.last?.timer?.ends == first)
  try fixture.runtime.execute(timer)
  #expect(try #require(fixture.shown.last?.timer?.ends) > first)
}

@Test func aPlayingDeckWaitsForTheTimer() throws {
  let plan = try DeckPlan(
    #"{"autoplay":true,"slides":[{"card":{"timer":{"seconds":60}}},{"card":{"title":"Weiter"}}]}"#)
  let deck = try plan.deck(pages: [], side: .right) { $0 }
  #expect(deck.duration() > 60 && deck.duration() < 70)
}

/// A link that a camera can read again.
@MainActor @Test func aQRCodeHasAnAddressOnTheStage() throws {
  let served = StageFiles(directory: URL(filePath: "/stage"), addons: nil, pictures: nil)
  let link = "https://example.com/a?b=c&d=ä"
  let address = try #require(
    URL(string: "avatar://stage/qr")?.appending(queryItems: [
      URLQueryItem(name: "text", value: link)
    ]))
  let (data, type) = try #require(served.content(of: address))
  #expect(type == "image/png")
  let image = try #require(CIImage(data: data))
  let detector = CIDetector(ofType: CIDetectorTypeQRCode, context: nil)
  let found = detector?.features(in: image).first as? CIQRCodeFeature
  #expect(found?.messageString == link)
}

@Test func aQRCodeMayStandAlone() throws {
  #expect(try card(#"{"qr":"https://example.com"}"#).qr == "https://example.com")
}

@Test func aTimerKeepsRunningWhenOnlyItsCaptionChanges() throws {
  let first = try card(#"{"text":"Kaffee","timer":{"seconds":60}}"#)
  let second = try card(#"{"text":"Gleich geht es weiter","timer":{"seconds":60}}"#)
  let longer = try card(#"{"text":"Kaffee","timer":{"seconds":90}}"#)
  #expect(first.source == second.source && first.source != longer.source)
}

@Test func aLineHoldsEveryDayOfAMonth() throws {
  let days = (1...31).map { #"{"label":"\#($0)","value":\#($0)}"# }.joined(separator: ",")
  #expect(try card(#"{"chart":{"kind":"line","values":[\#(days)]}}"#).entries == 31)
}
