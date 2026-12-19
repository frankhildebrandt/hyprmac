import Foundation
import TerminalWindow
import Testing
import VTSession

@Test func aDragCopiesOnlyTheSelectedTextAndJoinsSoftWraps() throws {
  let terminal = try Terminal()
  try terminal.resize(columns: 10, rows: 4)
  terminal.write(Data("> \u{1B}[32mGrüße 界abc\u{1B}[m\r\nneu rest".utf8))
  #expect(try terminal.selectedText() == nil)
  try terminal.select(.press(clicks: 1), x: 21, y: 9, cellWidth: 10, cellHeight: 20)
  try terminal.select(.drag, x: 29, y: 49, cellWidth: 10, cellHeight: 20)
  try terminal.select(.release, x: 29, y: 49, cellWidth: 10, cellHeight: 20)
  #expect(try terminal.selectedText() == "Grüße 界abc\nneu")
  try terminal.clearSelection()
  #expect(try terminal.selectedText() == nil)
}

@Test func twoClicksSelectAWordAndThreeSelectTheLogicalLine() throws {
  let terminal = try Terminal()
  try terminal.resize(columns: 10, rows: 4)
  terminal.write(Data("a Grüße abc\r\nnext".utf8))
  for (clicks, text) in [(2, "Grüße"), (3, "a Grüße abc"), (1, nil)] {
    try terminal.select(.press(clicks: clicks), x: 41, y: 9, cellWidth: 10, cellHeight: 20)
    try terminal.select(.release, x: 41, y: 9, cellWidth: 10, cellHeight: 20)
    #expect(try terminal.selectedText() == text)
  }
}

extension SessionTests {
  @Test(arguments: [1.0, 2.0])
  func theSelectedCellsAreHighlightedAboveTheShaderAtEitherScale(_ scale: Double) throws {
    let surface = try TerminalSurface(scale: scale, transparentBackground: true)
    let grid = try #require(surface.grid(width: 643, height: 325))
    let terminal = try Terminal()
    try terminal.resize(columns: grid.columns, rows: grid.rows)
    terminal.write(Data("first\r\n!COPY!".utf8))
    let texture = try testTexture(width: grid.width, height: grid.height)
    try surface.draw(terminal, grid: grid, into: texture)
    let original = readPixels(texture)
    let x = grid.left + 5 * grid.cellWidth
    let y = grid.top + grid.cellHeight + 1
    try grid.select(.press(clicks: 1), x: Double(x - 1), y: Double(y), in: terminal)
    try grid.select(.drag, x: Double(grid.left + grid.cellWidth + 1), y: Double(y), in: terminal)
    #expect(try terminal.selectedText() == "COPY")
    try surface.draw(terminal, grid: grid, into: texture)
    let selected = readPixels(texture)
    let line = y * grid.width + grid.left
    #expect(selected[line] == original[line])
    #expect(selected[line + grid.cellWidth] != original[line + grid.cellWidth])
    #expect(selected[line + 4 * grid.cellWidth] != original[line + 4 * grid.cellWidth])
    #expect(selected[line + 5 * grid.cellWidth] == original[line + 5 * grid.cellWidth])
    try terminal.clearSelection()
    try surface.draw(terminal, grid: grid, into: texture)
    #expect(readPixels(texture).elementsEqual(original))
  }
}

@Test func selectionClampsToTheGridAndIgnoresDragsAfterTheScreenChanges() throws {
  let terminal = try Terminal()
  try terminal.resize(columns: 12, rows: 4)
  terminal.write(Data("first\r\nsecond".utf8))
  try terminal.select(.press(clicks: 1), x: -40, y: -50, cellWidth: 10, cellHeight: 20)
  try terminal.select(.drag, x: 900, y: 29, cellWidth: 10, cellHeight: 20)
  #expect(try terminal.selectedText() == "first\nsecond")
  terminal.write(Data("\u{1B}[?1049h\u{1B}[Hdifferent".utf8))
  try terminal.select(.drag, x: 90, y: 6, cellWidth: 10, cellHeight: 20)
  try terminal.select(.release, x: 90, y: 6, cellWidth: 10, cellHeight: 20)
  #expect(try terminal.selectedText() == nil)
  terminal.write(Data("\u{1B}[?1049l".utf8))
  try terminal.clearSelection()
  try terminal.select(.drag, x: 12, y: 21, cellWidth: 10, cellHeight: 20)
  #expect(try terminal.selectedText() == nil)
}
