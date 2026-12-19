import AppKit
import TerminalWindow
import Testing

extension SessionTests {
  enum Gesture: CaseIterable, Sendable {
    case commandClick, drag, modifierReleased, changedURL, missedPress, scroll, lostFocus
  }

  @MainActor @Test(.timeLimit(.minutes(1)), arguments: Gesture.allCases)
  func aCommandClickRequiresAnUnchangedDestinationAndLeavesSelectionAlone(gesture: Gesture)
    async throws
  {
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    let (frames, report) = AsyncStream<Grid>.makeStream()
    var images = frames.makeAsyncIterator()
    let session = WindowSession(
      program: .fixture(fixture), display: { report.yield($0.grid) },
      event: { _ in report.finish() })
    defer { session.close() }
    var opened: [TerminalLink] = []
    let view = TerminalInputView(frame: NSRect(x: 0, y: 0, width: 800, height: 360))
    let editor = TerminalEditor(
      session: session, pasteboard: board,
      openLink: { opened.append($0) },
      warning: { _ in Issue.record("Unexpected paste") })
    view.editor = editor
    #expect(view.window == nil)
    let pixels = view.convertToBacking(view.bounds)
    let scale = pixels.width / view.bounds.width
    session.resize(width: Int(pixels.width), height: Int(pixels.height), scale: scale)
    let grid = try #require(await images.next())
    let link = "https://example.net/docs"
    editor.send(TerminalInput("y", control: true))
    editor.send(TerminalInput("\r\u{1B}[2K" + link))
    func mouse(_ type: NSEvent.EventType, _ x: Int, cmd: Bool = false) throws -> NSEvent {
      let point = CGPoint(
        x: Double(grid.left + x) / scale,
        y: 360 - Double(grid.top + 1) / scale)
      return try #require(
        NSEvent.mouseEvent(
          with: type, location: point, modifierFlags: cmd ? .command : [],
          timestamp: 0, windowNumber: 0, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
    }

    let overLink = try mouse(.mouseMoved, 2, cmd: true)
    repeat {
      _ = try #require(await images.next())
    } while await view.linkHint(for: overLink)?.address != link
    #expect(await view.linkHint(for: overLink)?.address == link)
    let plain = try mouse(.mouseMoved, 2)
    #expect(await view.linkHint(for: plain) == nil)
    let outside = try mouse(.mouseMoved, grid.cellWidth * 32, cmd: true)
    #expect(await view.linkHint(for: outside) == nil)

    view.mouseDown(with: try mouse(.leftMouseDown, 1))
    view.mouseDragged(with: try mouse(.leftMouseDragged, grid.cellWidth * 5 - 2))
    view.mouseUp(with: try mouse(.leftMouseUp, grid.cellWidth * 5 - 2))
    await editor.copy().value
    #expect(opened.isEmpty)
    #expect(board.string(forType: .string) == "https")
    let down = gesture == .missedPress ? grid.cellWidth * 30 : 2
    view.mouseDown(with: try mouse(.leftMouseDown, down, cmd: true))
    await editor.copy().value
    #expect(opened.isEmpty)
    var end = 2
    switch gesture {
    case .commandClick, .modifierReleased, .missedPress: break
    case .drag:
      end = grid.cellWidth * 4 - 2
      view.mouseDragged(with: try mouse(.leftMouseDragged, end, cmd: true))
    case .changedURL:
      editor.send(TerminalInput("\r\u{1B}[2Khttps://other.example.net/"))
      repeat {
        _ = try #require(await images.next())
      } while await view.linkHint(for: overLink)?.address != "https://other.example.net/"
    case .scroll:
      let scroll = try #require(
        CGEvent(
          scrollWheelEvent2Source: nil, units: .line, wheelCount: 1,
          wheel1: 1, wheel2: 0, wheel3: 0))
      view.scrollWheel(with: try #require(NSEvent(cgEvent: scroll)))
    case .lostFocus: _ = view.resignFirstResponder()
    }
    view.mouseUp(with: try mouse(.leftMouseUp, end, cmd: gesture != .modifierReleased))
    await editor.copy().value
    #expect(opened.map(\.address) == (gesture == .commandClick ? [link] : []))
    if gesture == .commandClick {
      #expect(board.string(forType: .string) == "https")
      #expect(await session.selectedText == "https")
    }
    if gesture == .drag { #expect(await session.selectedText == "http") }
  }
}
