import AppKit
import TerminalWindow
import Testing

extension SessionTests {
  @MainActor @Test(.timeLimit(.minutes(1)))
  func aClickReachesTheForegroundProgramAtTheVisibleCell() async throws {
    try await mouseProbe(expecting: "\u{1B}[<0;4;3M\u{1B}[<0;4;3m") { view, mouse in
      view.mouseDown(with: try mouse(.leftMouseDown, 4, 3, []))
      view.mouseUp(with: try mouse(.leftMouseUp, 4, 3, []))
    }
  }

  @MainActor @Test(.timeLimit(.minutes(1)))
  func shiftAtMouseDownReservesTheWholeDragForTextSelection() async throws {
    try await mouseProbe(expecting: "", selection: "https") { view, mouse in
      view.mouseDown(with: try mouse(.leftMouseDown, 1, 1, .shift))
      view.mouseDragged(with: try mouse(.leftMouseDragged, 6, 1, []))
      view.mouseUp(with: try mouse(.leftMouseUp, 6, 1, []))
    }
  }

  @MainActor @Test(.timeLimit(.minutes(1)))
  func aDragReportsOnlyChangedCellsAndPreservesModifiers() async throws {
    let drag = "\u{1B}[<24;4;3M\u{1B}[<56;5;3M\u{1B}[<24;5;3m"
    try await mouseProbe(expecting: drag) { view, mouse in
      let flags: NSEvent.ModifierFlags = [.control, .option]
      view.mouseDown(with: try mouse(.leftMouseDown, 4, 3, flags))
      for x in [4, 5, 5] {
        view.mouseDragged(with: try mouse(.leftMouseDragged, x, 3, flags))
      }
      view.mouseUp(with: try mouse(.leftMouseUp, 5, 3, flags))
    }
  }

  @MainActor @Test(.timeLimit(.minutes(1)))
  func rightAndMiddleButtonsKeepTheirOwnIdentities() async throws {
    let right = "\u{1B}[<2;4;3M\u{1B}[<34;5;3M\u{1B}[<2;5;3m"
    let middle = "\u{1B}[<1;4;3M\u{1B}[<33;5;3M\u{1B}[<1;5;3m"
    try await mouseProbe(expecting: right + middle) { view, mouse in
      view.rightMouseDown(with: try mouse(.rightMouseDown, 4, 3, []))
      view.rightMouseDragged(with: try mouse(.rightMouseDragged, 5, 3, []))
      view.rightMouseUp(with: try mouse(.rightMouseUp, 5, 3, []))
      view.otherMouseDown(with: try mouse(.otherMouseDown, 4, 3, []))
      view.otherMouseDragged(with: try mouse(.otherMouseDragged, 5, 3, []))
      view.otherMouseUp(with: try mouse(.otherMouseUp, 5, 3, []))
    }
  }

  @MainActor @Test(.timeLimit(.minutes(1)))
  func aPressInTheWindowPaddingCannotClickTheFirstColumn() async throws {
    try await mouseProbe(expecting: "") { view, mouse in
      view.mouseDown(with: try mouse(.leftMouseDown, 0, 3, []))
      view.mouseDragged(with: try mouse(.leftMouseDragged, 1, 3, []))
      view.mouseUp(with: try mouse(.leftMouseUp, 1, 3, []))
    }
  }

  @MainActor @Test(.timeLimit(.minutes(1)))
  func aProgramClickClearsThePreviousLocalHighlight() async throws {
    try await mouseProbe(expecting: "\u{1B}[<0;4;3M\u{1B}[<0;4;3m") { view, mouse in
      view.mouseDown(with: try mouse(.leftMouseDown, 1, 1, .shift))
      view.mouseDragged(with: try mouse(.leftMouseDragged, 6, 1, .shift))
      view.mouseUp(with: try mouse(.leftMouseUp, 6, 1, .shift))
      view.mouseDown(with: try mouse(.leftMouseDown, 4, 3, []))
      view.mouseUp(with: try mouse(.leftMouseUp, 4, 3, []))
    }
  }

  @MainActor @Test(.timeLimit(.minutes(1)))
  func clickingInScrollbackCannotOperateAnOffscreenProgram() async throws {
    try await mouseProbe(expecting: "", selection: "prior") { view, mouse in
      view.editor?.scroll(.top)
      view.mouseDown(with: try mouse(.leftMouseDown, 1, 1, []))
      view.mouseDragged(with: try mouse(.leftMouseDragged, 6, 1, []))
      view.mouseUp(with: try mouse(.leftMouseUp, 6, 1, []))
    }
  }

  @MainActor @Test(.timeLimit(.minutes(1)))
  func commandClicksAndCancelledLinksStayOutOfTheMouseStream() async throws {
    try await mouseProbe(expecting: "", openedLink: "https://example.net/docs") { view, mouse in
      view.mouseDown(with: try mouse(.leftMouseDown, 2, 1, .command))
      view.mouseUp(with: try mouse(.leftMouseUp, 2, 1, .command))
      view.mouseDown(with: try mouse(.leftMouseDown, 2, 1, .command))
      view.cancelLink()
      view.mouseUp(with: try mouse(.leftMouseUp, 2, 1, []))
    }
  }
}
