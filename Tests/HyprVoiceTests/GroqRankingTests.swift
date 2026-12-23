import Foundation
import HyprVoice
import Testing

private func expectPrompt(_ profile: VoiceProfile, context: String?, expected: String) async throws
{
  _ = try await CloudSpeech.transcribe(Data(), for: profile, key: "test", context: context) {
    request in
    let body = String(decoding: try #require(request.httpBody), as: UTF8.self)
    #expect(body.contains("name=\"prompt\"\r\n\r\n\(expected)\r\n--"))
    return (Data(#"{"text":"OK"}"#.utf8), 200)
  }
}

@Test(arguments: [VoiceModel.groqWhisper, .groqTurbo])
func groqPrioritizesOnlyWholePhrasesInApprovedContext(_ model: VoiceModel) async throws {
  let settings = try config(
    """
    option("model", "\(model.rawValue)")
    app("editor", {context="cloud"})
    word("editor", "Editor", {}, {cloud=true})
    word("*", "Kit", {}, {cloud=true})
    word("*", "Café", {"Coffee Shop"}, {cloud=true})
    word("*", "Private", {"Secret"})
    word("*", "Atlas", {}, {cloud=true})
    """)
  let context = "Toolkit Kit_2 COFFEE shop, Atlas."
  try await expectPrompt(
    settings.profile(for: "editor"), context: context,
    expected: "Café, Atlas, Editor, Kit\n" + context)
  try await expectPrompt(
    settings.profile(for: "other"), context: context,
    expected: "Kit, Café, Atlas")
}

@Test(arguments: [VoiceModel.groqWhisper, .groqTurbo])
func groqMatchesTheLongestPhraseBeforeCheckingCloudPermission(_ model: VoiceModel) async throws {
  let profile = try config(
    """
    app("editor", {model="\(model.rawValue)", context="cloud"})
    word("editor", "First", {}, {cloud=true})
    word("*", "HyprVoice", {"Voice"}, {cloud=true})
    word("*", "Voice Memos")
    """
  ).profile(for: "editor")
  try await expectPrompt(profile, context: "Voice Memos", expected: "First, HyprVoice\nVoice Memos")
  try await expectPrompt(
    profile, context: "Voice Memos, Voice", expected: "HyprVoice, First\nVoice Memos, Voice")
}

@Test(arguments: [VoiceModel.groqWhisper, .groqTurbo])
func groqReserves96BytesAndReturnsUnusedSpace(_ model: VoiceModel) async throws {
  let large = String(repeating: "ä", count: 60)
  let extra = String(repeating: "x", count: 99)
  let profile = try config(
    """
    option("model", "\(model.rawValue)")
    app("editor", {context="cloud"})
    word("*", "\(String(repeating: "🪴", count: 100))", {}, {cloud=true})
    word("*", "\(large)", {}, {cloud=true})
    word("*", "\(extra)", {}, {cloud=true})
    word("*", "Short", {}, {cloud=true})
    """
  ).profile(for: "editor")
  let end = String(repeating: "🪴", count: 24)
  try await expectPrompt(profile, context: "first " + end, expected: large + ", Short\n" + end)
  try await expectPrompt(profile, context: "OK", expected: large + ", " + extra + "\nOK")
}

@Test func groqFavoritesBreakTiesWithinScopeWithoutGrantingConsent() async throws {
  let profile = try config(
    """
    option("model", "groq-whisper-large-v3")
    word("*", "First", {}, {cloud=true})
    word("*", "Favorite", {}, {cloud=true, favorite=true})
    word("*", "Local", {}, {favorite=true})
    word("editor", "Editor", {}, {cloud=true, favorite=false})
    """
  ).profile(for: "editor")
  try await expectPrompt(profile, context: nil, expected: "Editor, Favorite, First")
  #expect(profile.cloudWords == ["Editor", "First", "Favorite"])
  #expect(throws: (any Error).self) { try config(#"word("*","X",{}, {favorite=1})"#) }
}

@Test func groqSkipsOnlyPotentiallyClippedLeadingMatches() async throws {
  let profile = try config(
    """
    app("editor", {model="groq-whisper-large-v3", context="cloud"})
    word("*", "First", {}, {cloud=true})
    word("*", "LumenKit", {}, {cloud=true})
    """
  ).profile(for: "editor")
  let end = String(repeating: "x", count: 490)
  let full = "LumenKit " + end
  try await expectPrompt(
    profile, context: full + "x",
    expected: "First, LumenKit\n" + String(end.prefix(208)))
  for known in [full, " " + full] {
    try await expectPrompt(
      profile, context: known,
      expected: "LumenKit, First\n" + String(end.prefix(208)))
  }
}

@Test func groqReturnsUnusableUnicodeBudgetToWholeSpellings() async throws {
  let word = String(repeating: "ä", count: 100)
  let profile = try config(
    """
    app("editor", {model="groq-whisper-large-v3", context="cloud"})
    word("*", "\(word)", {}, {cloud=true})
    """
  ).profile(for: "editor")
  let giant = "a" + String(repeating: "\u{0309}", count: 200)
  try await expectPrompt(profile, context: giant, expected: word)
  try await expectPrompt(profile, context: giant + "z", expected: word)
}
