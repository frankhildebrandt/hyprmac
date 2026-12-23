import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

@MainActor private struct Desk {
  let fixture: RuntimeFixture

  init() throws {
    fixture = try RuntimeFixture()
    try fixture.runtime.start()
  }

  var notices: [Notice] { fixture.shown.last?.notices ?? [] }

  @discardableResult func notify(_ json: String) throws -> String? {
    try fixture.runtime.execute(["avatar.notice.set", json])["notice"] as? String
  }
}

@MainActor @Test func aNoticeIsShownForAWhileAndThenLeaves() async throws {
  let desk = try Desk()
  defer { desk.fixture.close() }
  let id = try desk.notify(#"{"title":"Tea is ready","seconds":0.05}"#)
  #expect(desk.notices.map(\.id) == [id] && desk.notices.first?.kind == .info)
  #expect(await eventually { desk.notices.isEmpty })
}

@MainActor @Test func anUpdateKeepsTheNoticeAndItsOtherValues() async throws {
  let desk = try Desk()
  defer { desk.fixture.close() }
  try desk.notify(#"{"id":"build","title":"Build","text":"Release","seconds":0.05}"#)
  try desk.notify(#"{"id":"build","progress":0.4}"#)
  let running = try #require(desk.notices.first)
  #expect(running.title == "Build" && running.text == "Release" && running.progress == 0.4)
  #expect(running.seconds == 0)
  try await Task.sleep(for: .milliseconds(150))
  #expect(desk.notices == [running])
  try desk.notify(#"{"id":"build","progress":1,"kind":"success"}"#)
  #expect(desk.notices.first?.seconds == 8 && desk.notices.first?.kind == .success)
}

/// The stage draws how much time is left. It has to notice that the time begins again.
@MainActor @Test func theSameNoticeAgainBeginsItsTimeAgain() async throws {
  let desk = try Desk()
  defer { desk.fixture.close() }
  let tea = #"{"id":"tea","title":"Tea","seconds":0.6}"#
  try desk.notify(tea)
  let first = desk.notices
  try await Task.sleep(for: .milliseconds(400))
  try desk.notify(tea)
  #expect(desk.notices != first && desk.notices.count == 1)
  try await Task.sleep(for: .milliseconds(400))
  #expect(desk.notices.count == 1)
  #expect(await eventually { desk.notices.isEmpty })
}

@MainActor @Test func anErrorStaysWhileOthersCanMakeRoom() throws {
  let desk = try Desk()
  defer { desk.fixture.close() }
  try desk.notify(#"{"title":"e1","kind":"error"}"#)
  for title in 1...4 { try desk.notify(#"{"title":"\#(title)"}"#) }
  #expect(desk.notices.map(\.title) == ["e1", "2", "3", "4"])
  for title in 2...5 { try desk.notify(#"{"title":"e\#(title)","kind":"error"}"#) }
  #expect(desk.notices.map(\.title) == ["e2", "e3", "e4", "e5"])
}

@MainActor @Test func theOldestNoticeMakesRoomAndOneCanBeRemoved() throws {
  let desk = try Desk()
  defer { desk.fixture.close() }
  let ids = try (1...5).compactMap { try desk.notify(#"{"title":"\#($0)"}"#) }
  #expect(Set(ids).count == 5 && desk.notices.map(\.title) == ["2", "3", "4", "5"])
  try desk.fixture.runtime.execute(["avatar.notice.remove", ids[2]])
  #expect(desk.notices.map(\.title) == ["2", "4", "5"])
  #expect(throws: CommandError.self) {
    try desk.fixture.runtime.execute(["avatar.notice.remove", ids[2]])
  }
}

@MainActor @Test func aNoticeDoesNotComeBackAfterARestart() throws {
  let desk = try Desk()
  defer { desk.fixture.close() }
  try desk.notify(#"{"title":"Tea","seconds":0}"#)
  desk.fixture.restart()
  try desk.fixture.runtime.start()
  #expect(desk.notices.isEmpty && desk.fixture.shown.last != nil)
}

@Test(arguments: [
  ("{}", "title"), (#"{"title":"a","kind":"loud"}"#, "reminder"),
  (#"{"title":"a","progress":2}"#, "progress from"), (#"{"title":"a","seconds":-1}"#, "seconds"),
  (#"{"title":""}"#, "title"), (#"{"title":"a","id":"a b"}"#, "ID"),
  (#"{"title":"a","icon":"x"}"#, "icon"),
])
func aFaultyNoticeNamesItsFault(_ json: String, _ reason: String) {
  let error = #expect(throws: CommandError.self) {
    try AvatarCommand.validated(["avatar.notice.set", json])
  }
  #expect(error?.message.contains(reason) == true, "\(error?.message ?? "")")
}

@MainActor @Test func aPermanentNoticeStaysAfterAnUpdate() throws {
  let desk = try Desk()
  defer { desk.fixture.close() }
  try desk.notify(#"{"id":"call","title":"On air","seconds":0}"#)
  try desk.notify(#"{"id":"call","text":"Room 2"}"#)
  #expect(desk.notices.first?.seconds == 0 && desk.notices.first?.text == "Room 2")
}

@MainActor @Test func aNoticeThatIsReplacedByTheSameOneGetsItsWholeTime() async throws {
  let desk = try Desk()
  defer { desk.fixture.close() }
  try desk.notify(#"{"id":"tea","title":"Tea"}"#)
  let first = desk.notices
  try desk.fixture.runtime.execute(["avatar.notice.remove", "tea"])
  try desk.notify(#"{"id":"tea","title":"Tea"}"#)
  #expect(desk.notices != first)
}
