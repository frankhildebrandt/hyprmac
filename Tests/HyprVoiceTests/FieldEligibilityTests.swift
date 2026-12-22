import ApplicationServices
import Foundation
import HyprDictation
import Testing

@MainActor @Suite struct FieldEligibilityTests {
  @Test(arguments: [true, false])
  func onlyAFocusedEnabledEditableFieldCanExposeText(duringRead: Bool) {
    for (key, value): (String, CFTypeRef?) in [
      (kAXRoleAttribute, kAXStaticTextRole as CFString), (kAXRoleAttribute, nil),
      (kAXFocusedAttribute, kCFBooleanFalse), (kAXFocusedAttribute, nil),
      (kAXEnabledAttribute, kCFBooleanFalse), (kAXEnabledAttribute, nil),
      ("AXEditable", nil), ("AXEditable", kCFBooleanFalse),
    ] {
      let field = ContextField()
      if duringRead {
        field.onRead = { [unowned field] in field.attributes[key] = value }
      } else {
        field.attributes[key] = value
      }
      #expect(field.target().precedingText() == nil, "Invalid \(key)")
      #expect(field.queries.count == (duringRead ? 1 : 0))
    }
  }

  @Test func aWritableSelectionCanProveNativeEditabilityUnlessExplicitlyDenied() {
    let field = ContextField()
    field.attributes[kAXRoleAttribute] = kAXTextFieldRole as CFString
    field.writable = true
    field.attributes["AXEditable"] = nil
    #expect(field.target().precedingText() == "Hi 👋")
    var unsupported = AXError.attributeUnsupported
    field.attributes["AXEditable"] = AXValueCreate(.axError, &unsupported)
    #expect(field.target().precedingText() == "Hi 👋")
    field.attributes["AXEditable"] = kCFBooleanFalse
    #expect(field.target().precedingText() == nil)
    #expect(field.queries.count == 2)
  }

  @Test(arguments: [true, false])
  func protectedOrUnverifiableFieldsProvideNoText(duringRead: Bool) {
    var failure = AXError.cannotComplete
    for (key, value): (String, CFTypeRef?) in [
      (kAXSubroleAttribute, kAXSecureTextFieldSubrole as CFString),
      (kAXSubroleAttribute, kCFBooleanFalse), ("AXContainsProtectedContent", kCFBooleanTrue),
      ("AXContainsProtectedContent", AXValueCreate(.axError, &failure)),
    ] {
      let field = ContextField()
      if duringRead {
        field.onRead = { [unowned field] in field.attributes[key] = value }
      } else {
        field.attributes[key] = value
      }
      #expect(field.target().precedingText() == nil)
      #expect(field.queries.count == (duringRead ? 1 : 0))
    }
  }

  @Test func aCaretOutsideTheReportedFieldLengthIsNeverUsed() {
    for length: CFTypeRef? in [
      nil, NSNumber(value: -1), NSNumber(value: 4),
      NSNumber(value: NSNotFound), "6" as CFString,
    ] {
      let field = ContextField()
      field.attributes[kAXNumberOfCharactersAttribute] = length
      #expect(field.target().precedingText() == nil)
      #expect(field.queries.isEmpty)
    }
  }

  @Test func multipleOrInconsistentSelectionRangesAreAmbiguous() throws {
    func range(_ location: Int, _ length: Int = 0) throws -> AXValue {
      var range = CFRange(location: location, length: length)
      return try #require(AXValueCreate(.cfRange, &range))
    }
    let field = ContextField()
    let caret = try range(5)
    for selections: [CFTypeRef] in [
      [], [caret, caret], [caret, try range(9)], [try range(5, 1)], [try range(3)],
      [kCFBooleanTrue],
    ] {
      field.attributes[kAXSelectedTextRangesAttribute] = selections as CFArray
      #expect(field.target().precedingText() == nil)
    }
    #expect(field.queries.isEmpty)
    field.attributes[kAXSelectedTextRangesAttribute] = [caret] as CFArray
    #expect(field.target().precedingText() == "Hi 👋")
  }

  @Test func webEditorsRequireEvidenceOfEditabilityOnTheFocusedElementItself() {
    let field = ContextField()
    field.attributes[kAXRoleAttribute] = kAXGroupRole as CFString
    #expect(field.target().precedingText() == "Hi 👋")
    field.attributes["AXEditable"] = nil
    field.attributes[kAXInsertionPointLineNumberAttribute] = NSNumber(value: 2)
    #expect(field.target().precedingText() == nil)
    field.attributes[kAXIsEditableAttribute] = kCFBooleanTrue
    #expect(field.target().precedingText() == "Hi 👋")
    field.attributes["AXEditable"] = kCFBooleanFalse
    #expect(field.target().precedingText() == nil)
    field.attributes[kAXRoleAttribute] = "AXWebArea" as CFString
    field.attributes["AXEditable"] = kCFBooleanTrue
    #expect(field.target().precedingText() == nil)
    #expect(field.queries.count == 2)
  }

  @Test(arguments: [true, false])
  func theFieldMustStillReportTheExactCaretWhenCheckingItsAttributes(duringRead: Bool) {
    var moved = CFRange(location: 6, length: 0)
    let field = ContextField()
    let snapshot = AXValueCreate(.cfRange, &moved)
    let update = { [unowned field] in
      field.attributes[kAXSelectedTextRangeAttribute] = snapshot
    }
    if duringRead { field.onRead = update } else { update() }
    #expect(field.target().precedingText() == nil)
    #expect(field.queries.count == (duringRead ? 1 : 0))
  }

  @Test func aFieldReportingAnotherWindowCannotProvideContext() {
    let field = ContextField()
    field.attributes[kAXWindowAttribute] = AXUIElementCreateApplication(128413)
    #expect(field.target().precedingText() == nil)
    #expect(field.queries.isEmpty)
    field.attributes[kAXWindowAttribute] = field.window
    #expect(field.target().precedingText() == "Hi 👋")
  }
}
