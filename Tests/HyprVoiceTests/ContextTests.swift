import Foundation
import HyprConfig
import HyprIPC
import HyprVoice
import Testing

@Test func fieldContextUsesLocalHintsUnlessOneExactAppHasCloudPermission() throws {
  let prefs = try config(
    """
    option("model", "openai-live")
    app("com.example.editor", {context = "cloud"})
    app("com.example.private", {context = "off"})
    word("*", "HyprVoice", {}, {cloud = true})
    """)
  #expect(prefs.profile(for: "com.example.editor").context == .cloud)
  #expect(prefs.profile(for: "com.example.private").context == .off)
  #expect(prefs.profile(for: "com.example.editor.beta").context == .local)
  #expect(prefs.profile(for: "").context == .local)
}

@Test func fieldContextNeverAllowsBlanketCloudPermission() throws {
  for source in [
    "option('context', 'cloud')", "app('*', {context='cloud'})",
    "app('', {context='cloud'})", "option('context', 'enabled')",
    "app('private.app', {context='yes'})",
  ] {
    #expect(throws: CommandError.self) { try config(source) }
  }
  let prefs = try config("option('context','off') app('editor', {context='local'})")
  #expect(prefs.profile(for: "editor").context == .local)
  #expect(prefs.profile(for: "mail").context == .off)
}

@Test func fieldContextAddsRecentNamesAfterManualHintsForAppleDictation() throws {
  let profile = try config(
    """
    option("model", "apple-dictation")
    word("*", "HyprVoice", {"HyperVoice"})
    word("private.app", "Meier")
    """
  ).profile(for: "private.app")
  let hints = profile.appleHints(
    before: "arbeite mit Sabrina, MEIER und HyperVoice in SwiftUI für macOS. SwiftUI")
  #expect(hints == ["Meier", "HyprVoice", "SwiftUI", "macOS", "Sabrina"])
  #expect(profile.appleHints(before: nil) == ["Meier", "HyprVoice"])
}

@Test(.timeLimit(.minutes(1))) @MainActor
func appleDictationReadsContextOnceAfterConfirmationAndOnlyForThisRecording() async throws {
  let voice = runtime()
  voice.settings = try config(
    """
    option("model", "apple-dictation")
    word("*", "HyprVoice")
    app("private.app", {context = "local"})
    """)
  let field = contextField(voice, "bei SwiftUI und macOS")
  voice.dictation = { hints in
    #expect(hints == ["HyprVoice", "macOS", "SwiftUI"])
    return { audio, _, _ in
      for await _ in audio {}
      return "nur diktiert"
    }
  }
  var inserted = ""
  voice.insert = { _, words in
    inserted = words
    return true
  }
  try voice.execute(.start, remote: true)
  #expect(field.queries.count == 0)
  try voice.execute(.start)
  try voice.execute(.stop)
  try await waitForVoice { voice.state.dictation.phase == .idle }
  #expect(field.queries.count == 1)
  #expect(inserted == "nur diktiert")
  #expect(voice.state.profile?.dictionaryWords == ["HyprVoice"])
}

@MainActor func contextField(_ voice: VoiceRuntime, _ text: String) -> ContextField {
  let field = ContextField()
  field.bundle = "private.app"
  field.selection = NSRange(location: text.utf16.count, length: 0)
  field.result = text as NSString
  voice.target = field.target
  return field
}

@Test func appleDictationKeepsAdjacentNamesTogetherButRespectsManualVariantsAndPunctuation()
  throws
{
  let profile = try config(
    """
    option("model", "apple-dictation")
    word("*", "HyprVoice", {"Hyper Voice"})
    """
  ).profile(for: "editor")
  let context = "Hyper Voice mit Sabrina Maier und Markus Schmitt. Weiter geht es mit SwiftUI."
  #expect(
    profile.appleHints(before: context) == [
      "HyprVoice", "SwiftUI", "Weiter", "Markus Schmitt", "Sabrina Maier",
    ])
  #expect(profile.appleHints(before: "Erika\nMüller") == ["HyprVoice", "Müller", "Erika"])
}

@Test func appleDictationSkipsOnlyAPossiblyTruncatedLeadingHint() throws {
  let profile = try config("option('model', 'apple-dictation')").profile(for: "editor")
  let suffix = String(repeating: " ", count: 488) + " SwiftUI"
  let cut = "tHub" + suffix
  try #require(cut.utf16.count == 500)
  #expect(profile.appleHints(before: cut) == ["SwiftUI"])
  #expect(profile.appleHints(before: "Hub" + suffix) == ["SwiftUI", "Hub"])
  #expect(profile.appleHints(before: " Hub" + suffix) == ["SwiftUI", "Hub"])
}
