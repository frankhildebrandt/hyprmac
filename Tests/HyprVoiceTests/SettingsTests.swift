import Foundation
import HyprConfig
import HyprDictation
import HyprIPC
import HyprVoice
import Testing

func config(_ source: String) throws -> VoiceSettings {
  let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: file) }
  try source.write(to: file, atomically: true, encoding: .utf8)
  return try VoiceSettings.read(file)
}

@Test func theFrontmostAppSelectsAProfileWithoutChangingOtherApps() throws {
  let settings = try config(
    """
    option("language", "it")
    option("locale", "de-DE")
    option("model", "parakeet")
    app("com.apple.mail", {model = "openai", locale = "en-GB"})
    app("com.apple.dt.Xcode", {model = "whisper"})
    """)
  #expect(settings.language == .it)
  #expect(settings.profile(for: "com.apple.mail").model == .openai)
  #expect(settings.profile(for: "com.apple.mail").locale == "en-GB")
  #expect(settings.profile(for: "com.apple.dt.Xcode").model == .whisper)
  #expect(settings.profile(for: "com.apple.dt.Xcode").locale == "de-DE")
  #expect(settings.profile(for: "com.apple.mail.other").model == .parakeet)
  #expect(try config("").profile(for: "any").model == .apple)
  #expect(try config("").bindings.isEmpty)
}

@Test func invalidRulesNeverSilentlySelectAModelOrAnUnrelatedApp() {
  for input in [
    "option('locale', 'de; bad')", "option('locale', '')",
    "option('model','cloud-auto')", "app('com.example.*', {model='openai'})",
    "app('org.example', {typo=true})", "app('x', {model='apple'}) app('x', {model='openai'})",
  ] {
    #expect(throws: CommandError.self) { try config(input) }
  }
}

@Test func formattingRulesAreLocalToTheirApplication() throws {
  let prefs = try config(
    """
    app("editor", {punctuation="trim"})
    app("mail", {punctuation="sentence", newline="neue Zeile"})
    """)
  #expect(prefs.profile(for: "editor").format("Version 2.0.") == "Version 2.0")
  #expect(prefs.profile(for: "editor").format("Wirklich?") == "Wirklich?")
  #expect(
    prefs.profile(for: "mail").format("Guten Tag, neue Zeile vielen Dank")
      == "Guten Tag,\nvielen Dank.")
  #expect(prefs.profile(for: "chat").format("Test neue Zeile") == "Test neue Zeile")
}

@Test func spokenNamesAreReplacedAsWholePhrasesOnlyAndOutputIsLiteral() throws {
  let prefs = try config(
    """
    replace("*", "hyper voice", "HyprVoice")
    replace("editor", "dollar eins", "$1")
    """)
  let spoken = "HYPER VOICE, hyper voices, Dollar eins."
  #expect(prefs.profile(for: "editor").format(spoken) == "HyprVoice, hyper voices, $1.")
  #expect(prefs.profile(for: "chat").format(spoken) == "HyprVoice, hyper voices, Dollar eins.")
}

@Test func voiceShortcutsRequireExplicitUniqueLuaBindings() throws {
  let prefs = try config(
    """
    bind("ctrl+alt+cmd+v", "voice.hold")
    bind("ctrl+alt+x", "voice.cancel")
    """)
  #expect(prefs.bindings["ctrl+alt+cmd+v"] == ["voice.hold"])
  #expect(prefs.bindings["ctrl+alt+x"] == ["voice.cancel"])
  for source in [
    "bind('v','voice.hold')", "bind('ctrl+x','desktop.enable')",
    "bind('ctrl+x','voice.hold') bind('ctrl+y','voice.hold')",
    "bind('ctrl+alt+v','voice.hold') bind('option+ctrl+v','voice.cancel')",
  ] {
    #expect(throws: CommandError.self) { try config(source) }
  }
}

@Test func onePhysicalHoldStartsAndStopsOnceEvenWithKeyRepeat() {
  var key = HoldKey()
  let sequence = [false, true, true, true, false, false, true, false]
  let commands = sequence.compactMap { key.command(for: "voice.hold", pressed: $0) }
  #expect(commands == [.start, .stop, .start, .stop])
  let taps = [true, false].compactMap { key.command(for: "voice.cancel", pressed: $0) }
  #expect(taps == [.cancel])
}

@Test func onlyTheVoiceHoldCanBeBoundToRightOptionAlone() throws {
  let prefs = try config("bind('rightalt','voice.hold')")
  #expect(prefs.bindings == ["rightalt": ["voice.hold"]])
  #expect(throws: CommandError.self) { try config("bind('rightalt','voice.start')") }
  #expect(throws: CommandError.self) { try config("bind('alt','voice.hold')") }
  #expect(throws: CommandError.self) {
    try config("bind('ctrl+k','voice.hold') bind('rightalt','voice.hold')")
  }
}

@Test func rightOptionDistinguishesDictationFromATapOrSpecialCharacter() {
  func actions(_ events: [RightOption.Event]) -> [VoiceCommand] {
    var key = RightOption()
    return events.compactMap { key.receive($0) }
  }
  #expect(actions([.down, .up, .threshold]).isEmpty)
  #expect(actions([.down, .chord, .threshold, .up]).isEmpty)
  #expect(actions([.down, .threshold, .threshold, .up, .up]) == [.start, .stop])
  #expect(actions([.down, .threshold, .chord, .up]) == [.start, .cancel])
}

@Test func localModelsUseAbsolutePathsAndNeverAcceptShellCommands() throws {
  let prefs = try config(
    """
    option("whisper_binary", "/opt/Voice Tools/whisper-cli")
    option("whisper_model", "~/Voices/ggml.bin")
    option("parakeet_binary", "~/MLX/bin/parakeet-mlx")
    option("parakeet_model", "/Volumes/Models/parakeet-v3")
    option("external_binary", "/opt/Voice Tools/recognize")
    """)
  #expect(prefs.local.whisperBinary == "/opt/Voice Tools/whisper-cli")
  #expect(prefs.local.whisperModel == NSHomeDirectory() + "/Voices/ggml.bin")
  #expect(prefs.local.parakeetBinary == NSHomeDirectory() + "/MLX/bin/parakeet-mlx")
  #expect(prefs.local.parakeetModel == "/Volumes/Models/parakeet-v3")
  #expect(prefs.local.externalBinary == "/opt/Voice Tools/recognize")
  #expect(throws: CommandError.self) { try config("option('external_binary','sh -c echo')") }
  #expect(throws: CommandError.self) { try config("app('mail', {external_binary='/bin/foo'})") }
  #expect(throws: CommandError.self) { try config("option('openai_api_key','private')") }
}

@Test func voiceTemplateUsesRightOptionLocalSpeechAndProfilesWithNoRemoteDefaults() throws {
  let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent()
  let url = root.appending(path: "Examples/voice.lua")
  let settings = try VoiceSettings.read(url)
  #expect(settings.bindings == ["rightalt": ["voice.hold"]])
  #expect(settings.profile(for: "any").model == .apple)
  let profile = settings.profile(for: "any")
  #expect(profile.dictionaryWords == ["HyprVoice"])
  #expect(profile.cloudWords.isEmpty)
  #expect(
    profile.format("Hyper Voice Hyper-Voice HyperVoice hyprvoice")
      == "HyprVoice HyprVoice HyprVoice HyprVoice")
  #expect(settings.profile(for: "com.apple.mail").format("Hallo neue Zeile Welt") == "Hallo\nWelt.")
  #expect(settings.profile(for: "com.apple.dt.Xcode").format("Hyper Voice.") == "HyprVoice")
  #expect(settings.profile(for: "com.apple.MobileSMS").format("Bis später.") == "Bis später")
}

@Test func activatingTheTemplateNeverOverwritesAnExistingPersonalFile() throws {
  let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
  defer { try? FileManager.default.removeItem(at: directory) }
  let source = directory.appending(path: "voice.lua")
  let config = directory.appending(path: "config.lua")
  try "bind('rightalt','voice.hold')".write(to: source, atomically: true, encoding: .utf8)
  try VoiceSettings.install(source, at: config)
  #expect(try VoiceSettings.read(config).bindings["rightalt"] == ["voice.hold"])
  try "option('locale','fr-FR')".write(to: config, atomically: true, encoding: .utf8)
  #expect(throws: (any Error).self) { try VoiceSettings.install(source, at: config) }
  #expect(try VoiceSettings.read(config).profile(for: "any").locale == "fr-FR")
}

@Test func activeConfigurationSeparatesCarbonShortcutsAndListsEachSpeechLanguageOnce() throws {
  let prefs = try config(
    """
    option("locale", "de-DE")
    bind("rightalt", "voice.hold")
    bind("ctrl+alt+q","voice.cancel")
    app("editor", {locale="en-US",model="whisper"})
    app("mail", {model="apple"})
    """)
  #expect(prefs.speechLocales == ["de-DE", "en-US"])
  #expect(prefs.carbon == ["ctrl+alt+q": ["voice.cancel"]])
  #expect(prefs.rightOption)
  #expect(prefs.holdKey == "rightalt")
  let alternative = try config("bind('ctrl+alt+v','voice.hold')")
  #expect(!alternative.rightOption)
  #expect(alternative.carbon == alternative.bindings)
  #expect(try config("").holdKey == nil)
}

@Test @MainActor func theOptionObserverRequiresBothAnExplicitBindingAndCurrentAccess() throws {
  let setup = VoiceSetup()
  #expect(!setup.observeOption)
  setup.settings = try config("bind('rightalt','voice.hold')")
  #expect(!setup.observeOption)
  setup.trusted = true
  #expect(setup.observeOption)
  setup.trusted = false
  #expect(!setup.observeOption)
  setup.trusted = true
  setup.settings = try config("bind('ctrl+alt+v','voice.hold')")
  #expect(!setup.observeOption)
}

@Test func anAppSpellingIsNeverFedBackIntoAnotherReplacement() throws {
  let prefs = try config(
    """
    replace("*", "Code", "Quelltext")
    replace("mail", "Visual Studio Code", "VS Code")
    """)
  let spoken = "Visual Studio Code und Code"
  #expect(prefs.profile(for: "mail").format(spoken) == "VS Code und Quelltext")
  #expect(prefs.profile(for: "chat").format(spoken) == "Visual Studio Quelltext und Quelltext")
}

@Test func voiceVocabularyMatchesGermanCaseVariants() throws {
  let prefs = try config(#"replace("*", "Musterstraße", "Hauptweg")"#)
  let spoken = "MUSTERSTRASSE, Musterstraße, Musterstraßen"
  #expect(prefs.profile(for: "mail").format(spoken) == "Hauptweg, Hauptweg, Musterstraßen")
}

@Test func replacementsForAnAppThatCanNeverMatchAreRejected() throws {
  for bundle in ["com.example.editor ", "com.example.*", "", "**"] {
    #expect(throws: CommandError.self) { try config("replace('\(bundle)', 'one', 'two')") }
  }
}
