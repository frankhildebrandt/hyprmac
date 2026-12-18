import TerminalWindow
import Testing

@Test func onlyAnActualPresentAfterSubmissionCounts() throws {
  for invalid in [0, 0.9, 1.05, Double.nan, Double.infinity] {
    #expect(Presentation(start: 1, submitted: 1.1, presented: invalid) == nil)
  }
  let sample = try #require(Presentation(start: 1, submitted: 1.125, presented: 1.25))
  #expect(sample.toSubmitMS == 125)
  #expect(sample.toPresentMS == 250)
}
