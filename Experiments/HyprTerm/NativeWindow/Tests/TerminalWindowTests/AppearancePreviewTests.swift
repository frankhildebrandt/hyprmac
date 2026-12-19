import CoreGraphics
import Foundation
import TerminalWindow
import Testing

extension SessionTests {
  @Test func sampleUsesTheActualFontCursorAndShaderWithoutReadingTheSession() async throws {
    let renderer = AppearancePreview()
    var look = TerminalAppearance()
    try look.set(.cursor, to: "#44AAFF")
    try look.set(.background, to: "#231325")
    let first = try await renderer.render(look, scale: 2)
    func pixels(_ image: CGImage?) throws -> [UInt32] {
      let image = try #require(image)
      let data = try #require(image.dataProvider?.data)
      return (data as Data).withUnsafeBytes { Array($0.bindMemory(to: UInt32.self)) }
    }
    let small = try pixels(first.text)
    #expect(small.contains(0xff44_AAFF))
    #expect(small.first == 0)
    #expect(try pixels(first.backdrop).allSatisfy { $0 == 0xff23_1325 })
    try look.set(.size, to: "28")
    try look.set(.shader, to: "hot-pink-clouds")
    let next = try await renderer.render(look, scale: 2)
    let large = try pixels(next.text)
    #expect(large.count == small.count)
    #expect(large.count { $0 == 0xff44_AAFF } > small.count { $0 == 0xff44_AAFF })
    #expect(try pixels(next.backdrop).contains { $0 != 0xff23_1325 })
  }
}
