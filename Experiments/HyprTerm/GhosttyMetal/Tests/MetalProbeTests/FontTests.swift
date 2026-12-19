import Foundation
import GhosttySurface
import Metal
import Testing
import VTSession

extension MetalTests {
  @Test func aLargerPointSizeProducesLargerGhosttyCellsAtTheSameScale() throws {
    let source = try Terminal()
    try source.resize(columns: 40, rows: 8)
    let regular = try GhosttyRenderer()
    let large = try GhosttyRenderer(fontSize: 24)
    #expect(large.cellWidth > regular.cellWidth)
    #expect(large.cellHeight > regular.cellHeight)
    try large.draw(source) { texture in
      #expect(texture.width == large.cellWidth * 40)
      #expect(texture.height == large.cellHeight * 8)
    }
  }
}

extension MetalTests {
  @Test func aSystemFontChangesTheRenderedTextAndTheDefaultIsRestorable() throws {
    let source = try Terminal()
    try source.resize(columns: 12, rows: 2)
    source.write(Data("\u{1B}[?25lWi0ö \u{1B}[1mWi0ö".utf8))
    func pixels(_ family: String) throws -> [UInt32] {
      let renderer = try GhosttyRenderer(fontFamily: family)
      return try renderer.draw(source) { texture in
        var image = [UInt32](repeating: 0, count: texture.width * texture.height)
        texture.getBytes(
          &image, bytesPerRow: texture.width * 4,
          from: MTLRegionMake2D(0, 0, texture.width, texture.height), mipmapLevel: 0)
        return image
      }
    }
    let builtIn = try pixels("")
    let menlo = try pixels("Menlo")
    #expect(menlo.contains { $0 != 0xff00_0000 })
    #expect(!builtIn.elementsEqual(menlo))
    #expect(try builtIn.elementsEqual(pixels("")))
  }
}
