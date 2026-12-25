import HyprIPC
import HyprVoice
import Testing

@Test func theBuiltInModesAreOfferedButNoneRunsUntilItIsChosen() throws {
  let profile = try config("").profile(for: "mail")
  #expect(profile.modes.map(\.id) == ["proofread", "english"])
  #expect(profile.modes.map(\.engine) == [.apple, .translate])
  #expect(profile.startMode == nil)
}

@Test func luaAddsModesAndAdjustsBuiltInOnes() throws {
  let settings = try config(
    """
    mode("standup", {title="Standup", prompt="Write three bullet points.", engine="chatgpt", locale="en-US"})
    mode("proofread", {engine="chatgpt"})
    option("mode", "standup")
    app("editor", {mode="off"})
    app("mail", {mode="proofread"})
    """)
  let standup = try #require(settings.profile(for: "chat").startMode)
  #expect(standup.title == "Standup")
  #expect(standup.task == "Write three bullet points.")
  #expect(standup.engine == .chatgpt)
  #expect(standup.locale == "en-US")
  #expect(settings.profile(for: "editor").startMode == nil)
  let mail = try #require(settings.profile(for: "mail").startMode)
  #expect(mail.title == "Proofread")
  #expect(mail.engine == .chatgpt)
  #expect(settings.profile(for: "mail").modes.map(\.id).last == "standup")
}

@Test(arguments: [
  "mode('note', {title='Note'})", "mode('note', {prompt='Shorten.'})",
  "mode('Bad Name', {title='A', prompt='B'})", "mode('off', {title='A', prompt='B'})",
  "mode('note', {title='A', prompt='B', engine='other'})",
  "mode('note', {title='A', prompt='B', color='red'})",
  "mode('english', {title=''})", "mode('note', {title='A', engine='translate'})",
  "option('mode', 'missing')", "app('mail', {mode='missing'})",
])
func anIncompleteOrUnknownModeIsAnErrorInTheConfiguration(_ source: String) {
  #expect(throws: CommandError.self) { try config(source) }
}

@Test func theEarlierCorrectionOptionStartsTheProofreadingModeWithChatGPT() throws {
  let settings = try config(
    "app('mail', {rewrite='chatgpt'}) app('chat', {rewrite='chatgpt', mode='english'})")
  let mail = try #require(settings.profile(for: "mail").startMode)
  #expect(mail.id == "proofread")
  #expect(mail.engine == .chatgpt)
  #expect(settings.profile(for: "chat").startMode?.id == "english")
}

@Test @MainActor func aTemporaryStartModeWinsOverLuaUntilReset() throws {
  let setup = VoiceSetup()
  setup.settings = try config("app('mail', {mode='english'})")
  try setup.offer(["voice.preference", "mode", "proofread"])
  setup.acceptChange()
  #expect(setup.effective.profile(for: "mail").startMode?.id == "proofread")
  try setup.offer(["voice.preference", "mode", "off"])
  setup.acceptChange()
  #expect(setup.effective.profile(for: "mail").startMode == nil)
  #expect(throws: CommandError.self) { try setup.offer(["voice.preference", "mode", "missing"]) }
  setup.resetOverrides()
  #expect(setup.effective.profile(for: "mail").startMode?.id == "english")
}

@Test func theInstructionsNameTheLanguageAndKeepRequestsInTheText() throws {
  let modes = try config("mode('english', {engine='chatgpt'})").profile(for: "").modes
  let proofread = try #require(modes.first { $0.id == "proofread" })
  #expect(proofread.instructions(spoken: "de-DE").contains("in German"))
  #expect(proofread.instructions(spoken: "de-DE").contains("not the recipient"))
  let english = try #require(modes.first { $0.id == "english" })
  #expect(english.instructions(spoken: "de-DE").contains("in English"))
  #expect(!english.instructions(spoken: "de-DE").contains("German"))
}

@Test func aTranslationNeedsALanguageButNoPrompt() throws {
  let settings = try config(
    "mode('spanish', {title='Español', engine='translate', locale='es-ES'})")
  let spanish = try #require(settings.modes.last)
  #expect(spanish.engine == .translate)
  #expect(spanish.locale == "es-ES")
}

@Test @MainActor func aTranslationIsOfferedOnceItsLanguagesAreInstalled() async throws {
  let translator = LocalTranslator()
  translator.installed = { $0 == "de-DE" && $1 == "en-US" }
  #expect(translator.rewriter(from: "de-DE", to: "en-US") == nil)
  await translator.refresh(
    try config("option('locale', 'de-DE') app('chat', {locale='fr-FR'})"))
  #expect(translator.rewriter(from: "de-DE", to: "en-US") != nil)
  #expect(translator.rewriter(from: "fr-FR", to: "en-US") == nil)
}
