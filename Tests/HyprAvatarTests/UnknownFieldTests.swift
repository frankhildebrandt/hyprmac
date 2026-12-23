import HyprAvatarControl
import HyprIPC
import Testing

@Test(arguments: [
  ("avatar.notice.set", #"{"titel":"a"}"#, "titel in notice", ["title", "seconds"]),
  ("avatar.scene.set", #"{"light":1}"#, "light in scene", ["ambient", "spots"]),
  ("avatar.display.set", #"{"card":{"titel":"a"}}"#, "titel in card", ["title", "columns"]),
  ("avatar.display.set", #"{"zoomed":2}"#, "zoomed in display", ["card", "zoom", "focus"]),
  ("avatar.photo.set", #"{"scale":2}"#, "scale in photo", ["file", "zoom"]),
  ("avatar.deck.open", #"{"pages":[]}"#, "pages in deck", ["file", "slides"]),
  (
    "avatar.deck.open", #"{"slides":[{"card":{"title":"a"},"speech":"b"}]}"#,
    "speech in slides", ["say", "commands", "card", "size"]
  ),
])
func anUnknownFieldNamesTheKnownOnes(
  _ command: String, _ json: String, _ fault: String, _ known: [String]
) throws {
  let error = try #require(
    #expect(throws: CommandError.self) { try AvatarCommand.validated([command, json]) })
  let parts = error.message.split(separator: ". Expected one of ")
  #expect(parts.first?.hasSuffix("Unknown field " + fault) == true, "\(error.message)")
  let names = parts.last?.split(separator: ", ").map(String.init) ?? []
  #expect(Set(known).isSubset(of: names) && names == names.sorted(), "\(error.message)")
}
