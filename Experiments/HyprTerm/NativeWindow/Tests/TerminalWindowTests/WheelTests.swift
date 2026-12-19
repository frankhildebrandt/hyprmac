import Foundation
import TerminalWindow
import Testing
import VTSession

extension SessionTests {
  @Test func aMouseAwareProgramGetsWheelPressesAtTheVisibleCell() throws {
    let grid = try #require(Grid(width: 824, height: 500, scale: 1, cellWidth: 10, cellHeight: 20))
    let session = try start()
    let view = try session.attach()
    try session.send(TerminalInput("y", control: true))
    let modes = "\u{1B}[?1000h\u{1B}[?1006h"
    try session.send(TerminalInput(modes))
    try session.expect(Data(modes.utf8))
    #expect(try !session.wheel(rows: -2, grid: grid, x: 43, y: 55))
    try session.expect(Data("\u{1B}[<64;4;3M\u{1B}[<64;4;3M".utf8))
    #expect(try !session.wheel(rows: 1, grid: grid, x: 811, y: 489))
    try session.expect(Data("\u{1B}[<65;80;24M".utf8))
    #expect(try !session.wheel(rows: -1, grid: grid, x: 43, y: 55, control: true))
    try session.expect(Data("\u{1B}[<80;4;3M".utf8))
    #expect(try !view.followOutput())
  }
}

extension SessionTests {
  @Test func alternateScrollingUsesApplicationArrowsOnlyWhenRequested() throws {
    let grid = try #require(Grid(width: 824, height: 500, scale: 1, cellWidth: 10, cellHeight: 20))
    let session = try start()
    _ = try session.attach()
    try session.send(TerminalInput("y", control: true))
    for (mode, expected) in [
      ("?1049h\u{1B}[?1007h", "\u{1B}[A"),
      ("?1h", "\u{1B}OA"),
      ("?1007l", ""),
      ("?1049l", ""),
    ] {
      let command = "\u{1B}[" + mode
      try session.send(TerminalInput(command))
      try session.expect(Data(command.utf8))
      #expect(try !session.wheel(rows: -1, grid: grid, x: 43, y: 55))
      try session.send(TerminalInput("!"))
      try session.expect(Data((expected + "!").utf8))
    }
  }
}
