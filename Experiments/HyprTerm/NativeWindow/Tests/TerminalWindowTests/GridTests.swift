import TerminalWindow
import Testing

@Test func retinaOnlyFitsWholeCellsInsideTheInset() throws {
  let grid = try #require(
    Grid(width: 1280, height: 720, scale: 2, cellWidth: 19, cellHeight: 40))
  #expect(grid.columns == 64)
  #expect(grid.rows == 17)
  #expect(grid.left == 32)
  #expect(grid.top == 20)
}

@Test func undersizedViewsDoNotProduceZeroSizedTerminals() {
  let grid = Grid(width: 42, height: 27, scale: 2, cellWidth: 19, cellHeight: 40)
  #expect(grid == nil)
}
