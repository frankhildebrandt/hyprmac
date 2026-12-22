import Foundation
import Testing
import VTSession

@Test func mouseReportsFollowTheProgramsCurrentTrackingMode() throws {
  let terminal = try Terminal()
  func report(_ action: Terminal.SelectionEvent, x: Double = 31) throws -> Data? {
    try terminal.mouseReport(action, button: .left, x: x, y: 41, cellWidth: 10, cellHeight: 20)
  }

  let down = Terminal.SelectionEvent.press(clicks: 1)
  #expect(try report(down) == nil)
  terminal.write(Data("\u{1B}[?1000h".utf8))
  #expect(try report(down) == Data("\u{1B}[M $#".utf8))
  #expect(try report(.drag, x: 41) == Data())
  #expect(try report(.release) == Data("\u{1B}[M#$#".utf8))
  terminal.write(Data("\u{1B}[?1002h\u{1B}[?1006h".utf8))
  #expect(try report(down) == Data("\u{1B}[<0;4;3M".utf8))
  #expect(try report(.drag, x: 41) == Data("\u{1B}[<32;5;3M".utf8))
  #expect(try report(.release, x: 41) == Data("\u{1B}[<0;5;3m".utf8))
  terminal.write(Data("\u{1B}[?1002l\u{1B}[?1000l".utf8))
  #expect(try report(down) == nil)
}
