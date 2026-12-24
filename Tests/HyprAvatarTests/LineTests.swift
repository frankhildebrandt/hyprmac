import HyprAvatarControl
import Testing

@Test func aDirectionLastsUntilTheNextOne() {
  let lines = Line.all(in: "Hallo. [flüsternd] Das ist geheim. Psst! [] Und weiter.")
  #expect(lines.map(\.text) == ["Hallo.", "Das ist geheim.", "Psst!", "Und weiter."])
  #expect(lines.map(\.direction) == [nil, "flüsternd", "flüsternd", nil])
}

@Test func soundsAreSpokenButNotWritten() {
  let lines = Line.all(in: "Na <sigh>  gut. <short pause> Weiter! <laugh>")
  #expect(lines.map(\.text) == ["Na gut.", "Weiter!"])
  #expect(lines.map(\.script) == ["Na <sigh> gut. <short pause>", "Weiter! <laugh>"])
}

@Test(arguments: [
  "Das Feld a[index] ist leer.", "Siehe [Handbuch](https://example.org).", "Quelle [1] sagt ja.",
  "Aus x < y und y > z folgt nichts.", "Eine [offene Klammer.",
])
func otherBracketsBelongToTheText(_ text: String) {
  let lines = Line.all(in: text)
  #expect(lines.map(\.text) == [text] && lines.map(\.script) == [text])
  #expect(lines.allSatisfy { $0.direction == nil })
}

@Test func directionsWithoutWordsSayNothing() {
  #expect(Line.all(in: "[laut] <laugh> []").isEmpty)
}

@Test func subtitlesLeaveOutTheDirections() {
  let speech = Speech("[fröhlich] Guten <laugh> Tag.", after: nil)
  #expect(speech.phrases.map(\.text) == ["Guten Tag."])
}
