import HyprVoice
import Testing

@Test(.timeLimit(.minutes(1))) func aLanguageModelThatHangsIsStopped() async {
  await #expect(throws: VoiceFailure.timeout) {
    try await ModelDeadline.run(within: .milliseconds(20)) {
      try await Task.sleep(for: .seconds(50))
      return "late"
    }
  }
}

@Test func anAnswerInTimePassesTheDeadline() async throws {
  let words = try await ModelDeadline.run(within: .seconds(20)) { "in time" }
  #expect(words == "in time")
}
