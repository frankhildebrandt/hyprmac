import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private let comparison =
  #"{"title":"New","pictures":[{"file":"/a.png","label":"Before"},"/b.png"]}"#

private func display(_ card: String) throws -> Display {
  try DisplayPatch(#"{"card":\#(card)}"#)
    .applied(to: nil, sources: ["/slides/1.png", "/slides/2.png"], side: .right)
}

@Test func aCardComparesPictures() throws {
  let shown = try display(comparison)
  #expect(shown.card?.pictures?.map(\.label) == ["Before", nil])
  #expect(shown.pictures == ["/slides/1.png", "/slides/2.png"] && shown.card?.entries == 2)
  #expect(
    AvatarCommand.files(["avatar.display.set", #"{"card":\#(comparison)}"#]) == [
      "/a.png", "/b.png",
    ]
  )
}

@Test(arguments: [
  #"{"pictures":["/a.png"]}"#, #"{"pictures":["a.png","/b.png"]}"#,
  #"{"pictures":["/a.png","/b.png"],"items":["x"]}"#,
  #"{"pictures":["/a.png","/b.png"],"picture":"/c.png"}"#,
  #"{"pictures":["/a.png","/b.png"],"qr":"x"}"#,
])
func aFaultyComparisonIsRejected(_ card: String) {
  #expect(throws: CommandError.self) { try display(card) }
}

@Test func severalPicturesInMarkdownStandSideBySide() throws {
  let json = try TalkFile.expanded(#"{"file":"/talks/a.md"}"#) { _ in
    "# New\n![Before](one.png)\n![After](two.png)\n\nIt is faster."
  }
  let slide = try #require(try DeckPlan(json).deck(pages: [], side: .right) { $0 }.slides.first)
  #expect(slide.display?.pictures == ["/talks/one.png", "/talks/two.png"])
  #expect(slide.display?.card?.pictures?.map(\.label) == ["Before", "After"])
  #expect(slide.display?.card?.text == "It is faster.")
}
