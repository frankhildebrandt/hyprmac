import AppKit
import ApplicationServices
import Foundation
import HyprDictation
import HyprVoice
import Testing

@Test func aChangedFieldSelectionWindowOrSecureInputPreventsAutomaticInsertion() {
  let a = AXUIElementCreateApplication(77701)
  let b = AXUIElementCreateApplication(77702)
  let c = AXUIElementCreateApplication(77703)
  let caret = NSRange(location: 12, length: 0)
  let target = Focus(pid: 8, window: a, field: b, selection: caret, secure: false)
  #expect(target.matches(target))
  #expect(!target.matches(Focus(pid: 8, window: a, field: c, selection: caret, secure: false)))
  #expect(!target.matches(Focus(pid: 8, window: c, field: b, selection: caret, secure: false)))
  #expect(!target.matches(Focus(pid: 8, window: a, field: b, selection: nil, secure: false)))
  #expect(!target.matches(Focus(pid: 9, window: a, field: b, selection: caret, secure: false)))
  #expect(!target.matches(Focus(pid: 8, window: a, field: b, selection: caret, secure: true)))
  #expect(!target.matches(nil))
  let unknown = Focus(pid: 8, window: nil, field: nil, selection: nil, secure: false)
  #expect(!unknown.matches(unknown))
}

@Test @MainActor func thePasteFallbackRestoresRichClipboardContentUnlessItChanged() async throws {
  let board = NSPasteboard.withUniqueName()
  defer { board.releaseGlobally() }
  let original = NSPasteboardItem()
  original.setString("Before", forType: .string)
  original.setData(Data([42, 17]), forType: .rtf)
  try #require(board.writeObjects([original]))
  let sent = await Paste.deliver("Hallo 👋", on: board) {
    board.string(forType: .string) == "Hallo 👋"
  }
  #expect(sent)
  #expect(board.string(forType: .string) == "Before")
  #expect(board.data(forType: .rtf) == Data([42, 17]))
  _ = await Paste.deliver("Other words", on: board) {
    board.clearContents()
    board.setString("New personal copy", forType: .string)
    return true
  }
  #expect(board.string(forType: .string) == "New personal copy")
}

@Test func onlyEditableTargetsCanReceiveDictation() {
  func method(_ role: String, editable: Bool? = nil, writable: Bool = false) -> Insertion {
    Insertion.method(role: role, editable: editable, writableSelection: writable)
  }
  #expect(method("AXTextField", writable: true) == .direct)
  #expect(method("AXTextArea") == .paste)
  #expect(method("AXGroup", editable: true) == .paste)
  #expect(method("AXWebArea") == .manual)
  #expect(method("AXButton") == .manual)
  #expect(method("AXTextField", editable: false, writable: true) == .manual)
}

@Test func richWebEditorsReceiveANormalPasteEvenIfTheyAdvertiseWritableSelection() {
  for role in ["AXTextArea", "AXTextField", "AXGroup"] {
    let method = Insertion.method(
      role: role, editable: true, writableSelection: true, webEditor: true)
    #expect(method == .paste)
  }
  #expect(
    Insertion.method(role: "AXGroup", editable: nil, writableSelection: false, webEditor: true)
      == .manual)
  #expect(
    Insertion.method(role: "AXTextArea", editable: false, writableSelection: true, webEditor: true)
      == .manual)
}

@Test func overlayFollowsCaretOnEitherSideOfThePrimaryScreenAndStaysInsideItsDisplay() {
  let screen = CGRect(x: -1600, y: 40, width: 1600, height: 900)
  let panel = CGSize(width: 440, height: 154)
  func place(_ anchor: CGRect?) -> CGRect {
    OverlayPlacement.frame(for: anchor, available: screen, size: panel)
  }
  let caret = CGRect(x: -1400, y: 430, width: 0, height: 22)
  #expect(place(caret).minY > caret.maxY)
  let high = CGRect(x: -20, y: 900, width: 5, height: 30)
  #expect(place(high).maxY < high.minY)
  for anchor in [CGRect?.none, caret, high, screen] {
    #expect(screen.insetBy(dx: 10, dy: 10).contains(place(anchor)))
  }
  #expect(place(nil).midX == screen.midX)
}

@Test @MainActor func thePasteFallbackRestoresAnEmptyClipboard() async throws {
  let board = NSPasteboard.withUniqueName()
  defer { board.releaseGlobally() }
  board.clearContents()
  let sent = await Paste.deliver("Words", on: board) {
    board.string(forType: .string) == "Words"
  }
  #expect(sent)
  #expect(board.string(forType: .string) == nil)
  #expect(board.types?.isEmpty != false)
}
