import Foundation
import HyprIPC
import Testing

@testable import HyprAvatarApp

private func picture(_ data: Any = "AAAA") -> Message { ["index": 0, "isKey": true, "data": data] }

@Test func aPortionBringsItsPicturesAndTheirSetup() throws {
  let first = try FilmPortion(["setup": "AQID", "pictures": [picture()]] as Message)
  #expect(first.setup == Data([1, 2, 3]) && first.pictures.map(\.data) == [Data([0, 0, 0])])
  let empty = try FilmPortion(["pictures": [Message]()] as Message)
  #expect(empty.setup.isEmpty && empty.pictures.isEmpty)
}

/// Otherwise the film would lack pictures and still count as complete.
@Test func aPictureThatCannotBeReadEndsTheFilm() {
  let faults: [Any?] = [
    nil, Message(), ["setup": "AQID", "pictures": [picture("?")]] as Message,
    ["setup": "AQID", "pictures": [picture(7)]] as Message,
    ["setup": "AQID", "pictures": [["index": 0, "data": "AAAA"] as Message]] as Message,
    ["setup": "?", "pictures": [picture()]] as Message, ["pictures": [picture()]] as Message,
  ]
  for fault in faults { #expect(throws: CommandError.self) { try FilmPortion(fault) } }
}
