import Foundation
import GhosttySurface
import MetalProbe
import Pattern
import Testing
import VTSession

extension MetalTests {
  @Test func firstMetalFrameUsesTheRestoredTrueColorBackground() throws {
    let source = try Terminal()
    source.write(Data("\u{1B}[48;2;24;80;128m \u{1B}[0m".utf8))
    let restored = try Terminal(snapshot: source.snapshot())
    let frame = try Renderer(restored).draw()
    let cell = frame.cell(0, 0)
    #expect(!cell.isEmpty)
    #expect(cell.allSatisfy { $0 == 0xFF18_5080 })
    #expect(frame.cell(2, 0).allSatisfy { $0 == 0xFF00_0000 })
  }

  @Test func firstFrameCheckRejectsAnOtherwiseIdenticalHiddenCursor() throws {
    let pattern = Pattern(pid: 42)
    let terminal = try Terminal()
    let renderer = try Renderer(terminal)
    terminal.write(Data(pattern.ready.utf8) + pattern.before + pattern.after)
    let visible = try renderer.draw()
    terminal.write(Data("\u{1B}[?25l".utf8))
    let hidden = try renderer.draw()
    #expect(visible.cell(16, 8) != hidden.cell(16, 8))
    #expect(visible.cell(17, 8) == hidden.cell(17, 8))
    try visible.checkControls(pattern)
    #expect(throws: Mismatch.cursor) { try hidden.checkControls(pattern) }
  }

  @Test func firstFrameCheckRejectsAChangedBackground() throws {
    let pattern = Pattern(pid: 42)
    let terminal = try Terminal()
    let altered = String(decoding: pattern.after, as: UTF8.self)
      .replacingOccurrences(of: "24;80;128", with: "32;80;128")
    terminal.write(Data(pattern.ready.utf8) + pattern.before + Data(altered.utf8))
    let frame = try Renderer(terminal).draw()
    #expect(throws: Mismatch.color) { try frame.checkControls(pattern) }
  }

  @Test(arguments: ["Ψ界", "Ω語"])
  func firstFrameCheckRejectsDifferentUnicodeOfTheSameWidth(_ label: String) throws {
    let pattern = Pattern(pid: 42)
    let terminal = try Terminal()
    let altered = String(decoding: pattern.after, as: UTF8.self)
      .replacingOccurrences(of: "Ω界", with: label)
    terminal.write(Data(pattern.ready.utf8) + pattern.before + Data(altered.utf8))
    let frame = try Renderer(terminal).draw()
    #expect(throws: Mismatch.unicode) { try frame.checkControls(pattern) }
  }
}

extension MetalTests {
  @Test func retinaDrawsMorePixelsForTheSameGrid() throws {
    let source = try Terminal()
    let normal = try Renderer(source).draw()
    let retina = try Renderer(source, scale: 2).draw()
    #expect(retina.cell(1, 0).count > normal.cell(1, 0).count * 3)
    #expect(retina.cell(1, 0).allSatisfy { $0 == 0xFF00_0000 })
  }
}

extension MetalTests {
  @Test func theMeasuredCellMatchesTheBorrowedRetinaTexture() throws {
    let source = try Terminal()
    try source.resize(columns: 51, rows: 13)
    let renderer = try GhosttyRenderer(scale: 2)
    try renderer.draw(source) { texture in
      #expect(texture.width == 51 * renderer.cellWidth)
      #expect(texture.height == 13 * renderer.cellHeight)
      #expect(texture.iosurface != nil)
    }
  }
}

extension MetalTests {
  @Test func aNestedDrawCannotInvalidateABorrowedTexture() throws {
    let source = try Terminal()
    let renderer = try GhosttyRenderer()
    try renderer.draw(source) { _ -> Void in
      #expect(throws: (any Error).self) { try renderer.draw(source) { _ in } }
    }
    try renderer.draw(source) { _ in }
  }
}

extension MetalTests {
  @Test func snapshotRendersTheOwnersDefaultBackground() throws {
    let source = try Terminal()
    try source.setColors(foreground: 0xE2_E6EF, background: 0x16_181D)
    let restored = try Terminal(snapshot: source.snapshot())
    let frame = try Renderer(restored).draw()
    #expect(frame.cell(2, 0).allSatisfy { $0 == 0xFF16_181D })
  }
}
