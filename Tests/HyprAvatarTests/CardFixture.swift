import HyprAvatarControl
import HyprIPC
import Testing

/// The card of a display with this content.
func card(_ json: String) throws -> Card {
  let patch = try DisplayPatch(#"{"card":\#(json)}"#)
  return try #require(try patch.applied(to: nil, sources: [], side: .right).card)
}

/// The slides of a Markdown file as the display would show them.
func slides(_ markdown: String) throws -> [Deck.Slide] {
  try DeckPlan(TalkFile.expanded(#"{"file":"/talks/year.md"}"#) { _ in markdown })
    .deck(pages: [], side: .right) { $0 }.slides
}
