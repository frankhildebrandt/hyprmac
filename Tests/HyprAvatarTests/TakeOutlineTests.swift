import Testing

@testable import HyprAvatarApp

/// A small picture in which # belongs to the person.
private func matte(_ rows: String...) -> TakeOutline.Matte {
  TakeOutline.Matte(width: rows[0].count, values: rows.joined().map { $0 == "#" ? 255 : 0 })
}

private let sitting = matte("........", "..##....", "..##....", "######..", "######..")

@Test func somebodyWhoReachesTheLowerEdgeSitsAtADesk() throws {
  let outline = try #require(TakeOutline([sitting]))
  #expect(outline.top == 0.2 && outline.bottom == 1 && outline.hasDesk)
  #expect(outline.center == 3.0 / 8)
}

@Test func somebodyVisibleDownToTheFeetNeedsNoDesk() throws {
  let whole = matte("........", "...#....", "...#....", "...#....", "...#....", "........")
  let outline = try #require(TakeOutline([whole]))
  #expect(!outline.hasDesk && outline.top == 1.0 / 6 && outline.bottom == 5.0 / 6)
}

@Test func somebodyBehindATableOfTheirOwnStillGetsADesk() throws {
  let outline = try #require(
    TakeOutline([matte("........", "..##....", ".####...", ".####...", "........")]))
  #expect(outline.hasDesk && outline.bottom == 0.8)
}

@Test func aSingleMovementDoesNotChangeTheUsualPlace() throws {
  let raised = matte("......##", "..##..##", "..##.##.", "######..", "######..")
  let gone = matte("........", "........", "........", "........", "........")
  #expect(TakeOutline([sitting, raised, sitting, gone]) == TakeOutline([sitting]))
}

@Test func anEmptyPictureHasNoOutline() {
  #expect(TakeOutline([matte("....", "....")]) == nil && TakeOutline([]) == nil)
}
