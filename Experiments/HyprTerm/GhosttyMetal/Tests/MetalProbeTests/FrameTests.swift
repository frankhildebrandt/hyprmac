import Foundation
import MetalProbe
import Testing
import VTSession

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
