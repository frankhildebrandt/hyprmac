import ApplicationServices
import Foundation
import HyprDictation
import Testing

@MainActor struct SpacingTests {
  private func spaced(_ text: String, after character: String) -> String {
    let field = ContextField()
    field.result = character as CFString
    return field.target().spaced(text)
  }

  @Test(arguments: [".", "!", "?", ",", ":", ";", "…", ")", "t", "ß", "7"])
  func aSecondDictationIsSeparatedFromTheTextBeforeIt(_ character: String) {
    #expect(spaced("Also weiter.", after: character) == " Also weiter.")
    #expect(spaced("3 Dinge", after: character) == " 3 Dinge")
  }

  @Test(arguments: [" ", "\n", "\u{A0}", "(", "/", "-", "@", "„", "\u{FFFC}"])
  func existingSpacesAndOpeningCharactersStayAttached(_ character: String) {
    #expect(spaced("Also weiter.", after: character) == "Also weiter.")
  }

  @Test func punctuationAndLineBreaksFollowDirectly() {
    #expect(spaced(", oder?", after: "t") == ", oder?")
    #expect(spaced("\nNeu", after: ".") == "\nNeu")
  }

  @Test func onlyTheCharacterBeforeTheCaretIsRead() {
    let field = ContextField()
    field.result = "." as CFString
    #expect(field.target().spaced("Also") == " Also")
    #expect(field.queries == [NSRange(location: 4, length: 1)])
  }

  @Test(arguments: [
    NSRange?.none, NSRange(location: 0, length: 0), NSRange(location: NSNotFound, length: 0),
  ])
  func nothingIsReadAtTheStartOrWithoutACaret(_ selection: NSRange?) {
    let field = ContextField()
    field.selection = selection
    #expect(field.target().spaced("Also") == "Also")
    #expect(field.queries.isEmpty)
  }

  @Test func protectedOrSilentFieldsReceiveTheTextUnchanged() {
    let field = ContextField()
    field.secure = true
    #expect(field.target().spaced("Also") == "Also")
    #expect(field.queries.isEmpty)
    field.secure = false
    for reply: CFTypeRef? in [nil, kCFBooleanTrue, "" as CFString, "zu lang" as CFString] {
      field.result = reply
      #expect(field.target().spaced("Also") == "Also")
    }
  }
}
