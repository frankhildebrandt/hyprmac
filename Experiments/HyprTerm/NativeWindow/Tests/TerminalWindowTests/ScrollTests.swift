import Foundation
import TerminalWindow
import Testing
import VTSession

private func firstVisibleLine(_ terminal: Terminal) throws -> String? {
  try terminal.select(.press(clicks: 3), x: 1, y: 1, cellWidth: 10, cellHeight: 20)
  try terminal.select(.release, x: 1, y: 1, cellWidth: 10, cellHeight: 20)
  let line = try terminal.selectedText()
  try terminal.clearSelection()
  return line
}

@Test func scrollingMovesTheViewportAndKeepsTheSameRowDuringOutput() throws {
  let terminal = try Terminal()
  try terminal.resize(columns: 16, rows: 4)
  terminal.write(Data((1...12).map { "line-\($0)" }.joined(separator: "\r\n").utf8))
  #expect(try firstVisibleLine(terminal) == "line-9")
  #expect(try terminal.scrollViewport(by: -3))
  #expect(try firstVisibleLine(terminal) == "line-6")
  terminal.write(Data("\r\nline-13".utf8))
  #expect(try firstVisibleLine(terminal) == "line-6")
  #expect(try terminal.scrollViewport(by: -100))
  #expect(try firstVisibleLine(terminal) == "line-1")
  #expect(try !terminal.scrollViewport(by: -1))
  #expect(try terminal.scrollViewport(by: 2))
  #expect(try firstVisibleLine(terminal) == "line-3")
  #expect(try terminal.followOutput())
  #expect(try firstVisibleLine(terminal) == "line-10")
  #expect(try !terminal.followOutput())
}

extension SessionTests {
  @Test func aReattachedWindowCanScrollMoreThanTheProbeHistory() throws {
    let session = try start()
    let live = try session.attach()
    try session.send(TerminalInput("y", control: true))
    let lines = (1...1400).map { "\r\nline-\($0)" }.joined()
    for start in stride(from: 0, to: lines.utf8.count, by: 2048) {
      let chunk = String(decoding: lines.utf8.dropFirst(start).prefix(2048), as: UTF8.self)
      try session.send(TerminalInput(chunk))
      try session.expect(Data(chunk.utf8))
    }
    #expect(try live.scrollViewport(by: -1100))
    #expect(try firstVisibleLine(live) == "line-277")
    session.detach()
    let restored = try session.attach()
    #expect(try restored.scrollViewport(by: -1100))
    #expect(try firstVisibleLine(restored) == "line-277")
  }
}

@Test func scrollWheelStepsAndRetinaTrackpadMotionHaveTheSameDirection() {
  var motion = WheelMotion()
  #expect(motion.rows(deltaY: 1, precise: false, cellHeight: 20) == -1)
  #expect(motion.rows(deltaY: -2, precise: false, cellHeight: 20) == 2)
  #expect(motion.rows(deltaY: 0.1, precise: false, cellHeight: 20) == -1)
  #expect(motion.rows(deltaY: 9, precise: true, cellHeight: 20) == 0)
  #expect(motion.rows(deltaY: 12, precise: true, cellHeight: 20) == -1)
  #expect(motion.rows(deltaY: 19, precise: true, cellHeight: 20) == -1)
  #expect(motion.rows(deltaY: -46, precise: true, cellHeight: 20) == 2)
  #expect(motion.rows(deltaY: -15, precise: true, cellHeight: 20, began: true) == 0)
  #expect(motion.rows(deltaY: .nan, precise: true, cellHeight: 20) == 0)
  #expect(motion.rows(deltaY: .infinity, precise: false, cellHeight: 20) == 0)
  #expect(motion.rows(deltaY: 0, precise: false, cellHeight: 20) == 0)
  #expect(motion.rows(deltaY: 1e15, precise: true, cellHeight: 20) == -64)
}
