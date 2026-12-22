import ApplicationServices
import Foundation
import HyprDictation
import Testing

@MainActor @Suite struct FieldContextTests {
  @Test func onlyTheTextBeforeTheCaretIsQueriedInUTF16() {
    let field = ContextField()
    #expect(field.target().precedingText() == "Hi 👋")
    #expect(field.queries == [NSRange(location: 0, length: 5)])
  }

  @Test func aLongFieldOnlyExposesTheLast500UTF16UnitsBeforeTheCaret() {
    let field = ContextField()
    field.selection = NSRange(location: 1234, length: 0)
    let tail = String(repeating: "🎙", count: 250)
    field.result = tail as CFString
    #expect(field.target().precedingText() == tail)
    #expect(field.queries == [NSRange(location: 734, length: 500)])
  }

  @Test(arguments: [
    NSRange?.none, NSRange(location: 0, length: 0), NSRange(location: -1, length: 0),
    NSRange(location: NSNotFound, length: 0), NSRange(location: 5, length: 1),
    NSRange(location: 5, length: -1),
  ])
  func missingInvalidOrNonemptySelectionsNeverRequestText(_ selection: NSRange?) {
    let field = ContextField()
    field.selection = selection
    #expect(field.target().precedingText() == nil)
    #expect(field.queries.isEmpty)
  }

  @Test func aMissingOrMismatchedRangeResponseIsDiscardedWithoutRetrying() {
    for reply: CFTypeRef? in [
      nil, kCFBooleanTrue, "" as CFString, "Hi!" as CFString,
      "Hi 👋!" as CFString, String(repeating: "A", count: 501) as CFString,
    ] {
      let field = ContextField()
      field.result = reply
      #expect(field.target().precedingText() == nil)
      #expect(field.queries == [NSRange(location: 0, length: 5)])
    }
  }

  @Test func blankUnsafeOrBrokenTextIsDiscarded() {
    for reply in [
      " \n  \n", "a\u{0}bcd", "abcd\u{1B}", "abcd\u{7F}", "\u{85}abcd",
      "\u{202E}abcd", "\u{FFFD}abcd",
    ] {
      let field = ContextField()
      field.result = reply as CFString
      #expect(field.target().precedingText() == nil)
    }
  }

  @Test(arguments: [true, false])
  func eachCaptureAllowsOnlyOneAttemptEvenAcrossCopies(succeeds: Bool) {
    let field = ContextField()
    let target = field.target()
    let copy = target
    if !succeeds { field.result = nil }
    #expect(target.precedingText() == (succeeds ? "Hi 👋" : nil))
    field.result = "Again" as CFString
    #expect(copy.precedingText() == nil)
    #expect(field.queries.count == 1)
    #expect(field.target().precedingText() == "Again")
  }

  @Test(arguments: [true, false])
  func theCapturedEditableFocusMustBeIdenticalBeforeAndAfterReading(duringRead: Bool) {
    for change: (ContextField) -> Void in [
      { $0.pid += 1 }, { $0.window = AXUIElementCreateApplication(128413) },
      { $0.field = AXUIElementCreateApplication(128414) }, { $0.field = nil },
      { $0.window = nil }, { $0.selection = NSRange(location: 6, length: 0) },
      { $0.selection = NSRange(location: 5, length: 2) }, { $0.selection = nil },
      { $0.bundle = "other.app" }, { $0.secure = true },
    ] {
      let field = ContextField()
      let target = field.target()
      if duringRead {
        field.onRead = { [unowned field] in change(field) }
      } else {
        change(field)
      }
      #expect(target.precedingText() == nil)
      #expect(field.queries.count == (duringRead ? 1 : 0))
    }
  }

  @Test(arguments: [true, false])
  func permissionIsRequiredBeforeAndAfterReading(duringRead: Bool) {
    let field = ContextField()
    field.trusted = duringRead
    field.onRead = { [unowned field] in field.trusted = false }
    let target = field.target()
    #expect(target.precedingText() == nil)
    #expect(field.queries.count == (duringRead ? 1 : 0))
    field.trusted = true
    field.onRead = {}
    #expect(target.precedingText() == nil)
  }

  @Test func aMissingAppIdentityCannotAuthorizeReading() {
    let field = ContextField()
    field.bundle = ""
    #expect(field.target().precedingText() == nil)
    field.bundle = "example.editor"
    field.pid = 0
    #expect(field.target().precedingText() == nil)
    #expect(field.queries.isEmpty)
  }

  @Test(arguments: [true, false])
  func cancelledDictationCannotReturnContext(duringRead: Bool) async {
    let field = ContextField()
    let task = Task { @MainActor in
      let cancel = { withUnsafeCurrentTask { task in task?.cancel() } }
      if duringRead {
        field.onRead = { cancel() }
      } else {
        cancel()
      }
      return field.target().precedingText()
    }
    #expect(await task.value == nil)
    #expect(field.queries.count == (duringRead ? 1 : 0))
  }

  @Test(arguments: [true, false])
  func metadataCannotOutlivePermission(afterRead: Bool) {
    let field = ContextField()
    field.onMetadata = { [unowned field] in
      if !afterRead || !field.queries.isEmpty { field.trusted = false }
    }
    #expect(field.target().precedingText() == nil)
    #expect(field.queries.count == (afterRead ? 1 : 0))
  }

  @Test func aRangeSplittingASurrogatePairIsDiscardedWithoutExpandingIt() {
    let field = ContextField()
    field.selection = NSRange(location: 501, length: 0)
    let units: [UniChar] = [0xDE00] + Array(repeating: 97, count: 499)
    field.result = CFStringCreateWithCharacters(nil, units, units.count)
    #expect(field.target().precedingText() == nil)
    #expect(field.queries == [NSRange(location: 1, length: 500)])
  }
}
