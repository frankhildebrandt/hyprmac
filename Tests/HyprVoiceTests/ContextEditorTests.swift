import AppKit
import Foundation
import HyprConfig
import HyprVoice
import SwiftUI
import Testing

@Test @MainActor func choosingADifferentAppNeverCarriesOverACloudGrant() throws {
  let dictionary = temporaryDictionary()
  defer { try? FileManager.default.removeItem(at: dictionary.deletingLastPathComponent()) }
  let setup = VoiceSetup(dictionaryFile: dictionary)
  setup.settings = try config(
    """
    app("chat", {context="off"})
    app("editor", {context="cloud"})
    app("mail", {model="apple"})
    """)
  try setup.contexts.set(.local, for: "editor")
  try setup.contexts.set(.off, for: "notes")
  #expect(setup.contextBundles == ["chat", "editor", "notes"])
  var editor = ContextEditor()
  editor.select("editor", in: setup)
  #expect(editor.mode == .local)
  #expect(!editor.canSave)
  editor.mode = .cloud
  #expect(editor.canSave)
  editor.select("chat", in: setup)
  #expect(editor.mode == nil)
  #expect(!editor.canSave)
  editor.mode = .cloud
  let approved = editor.save(in: setup)
  try #require(approved)
  #expect(setup.effective.profile(for: "chat").context == .cloud)
  #expect(!editor.canSave)
  editor.select("editor", in: setup)
  editor.mode = nil
  #expect(editor.canSave)
  let restored = editor.save(in: setup)
  try #require(restored)
  #expect(setup.effective.profile(for: "editor").context == .cloud)
  #expect(setup.contexts.modes["editor"] == nil)
  editor.select("*", in: setup)
  editor.mode = .cloud
  #expect(!editor.canSave)
}

@Test @MainActor func theFieldContextEditorFitsInsideTheDictationPage() throws {
  let dictionary = temporaryDictionary()
  defer { try? FileManager.default.removeItem(at: dictionary.deletingLastPathComponent()) }
  let setup = VoiceSetup(dictionaryFile: dictionary)
  for number in 0..<8 {
    try setup.contexts.set(.local, for: "example.editor.\(number)")
  }
  var editor = ContextEditor()
  editor.select("example.editor.0", in: setup)
  editor.mode = .cloud
  let preview = ContextPreferences(setup: setup, editor: editor)
    .frame(width: 500)
  let renderer = ImageRenderer(content: preview)
  let image = try #require(renderer.cgImage)
  #expect(image.width == 500)
  #expect(image.height <= 385)
  #expect(image.height > 200)
}

private let previews = ProcessInfo.processInfo.environment["HYPRVOICE_RENDER_TEST_DIR"]

@Test(.enabled(if: previews != nil)) @MainActor
func drawFieldContextConsentInAllFiveLanguagesWithoutOpeningAWindow() throws {
  let directory = URL(filePath: try #require(previews))
  let originalWindows = NSApp?.windows.count ?? 0
  let bundle =
    ProcessInfo.processInfo.environment["HYPRVOICE_RENDER_BUNDLE"]
    .flatMap(Bundle.init(path:)) ?? .main
  let dictionary = temporaryDictionary()
  defer { try? FileManager.default.removeItem(at: dictionary.deletingLastPathComponent()) }
  let setup = VoiceSetup(bundle: bundle, dictionaryFile: dictionary)
  setup.settings = try config("app('com.example.editor', {context='local'})")
  for language in [AppLanguage.de, .en, .es, .fr, .it] {
    setup.overrides.language = language
    var editor = ContextEditor()
    editor.select("com.example.editor", in: setup)
    editor.mode = .cloud
    let preview = ContextPreferences(setup: setup, editor: editor).frame(width: 500)
      .padding(22).background(Color(white: 0.12)).environment(\.colorScheme, .dark)
    let renderer = ImageRenderer(content: preview)
    renderer.scale = 2
    let image = try #require(renderer.cgImage)
    #expect(image.width == 1088)
    #expect(image.height <= 858)
    let data = try #require(
      NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
    try data.write(to: directory.appending(path: language.rawValue + "-context.png"))
  }
  #expect(NSApp?.windows.count ?? 0 == originalWindows)
}

@Test @MainActor func theContextEditorIsAnInAppPageWithTheSettingsWindowSize() throws {
  let setup = VoiceSetup(dictionaryFile: temporaryDictionary())
  setup.page = try #require(VoicePage(rawValue: "fieldContext"))
  let image = try #require(ImageRenderer(content: VoicePreferences(setup)).cgImage)
  #expect(image.width == 544)
  #expect(image.height == 640)
}

@Test @MainActor func aConcurrentAppRuleChangeRequiresANewDecision() throws {
  let dictionary = temporaryDictionary()
  defer { try? FileManager.default.removeItem(at: dictionary.deletingLastPathComponent()) }
  let setup = VoiceSetup(dictionaryFile: dictionary)
  try setup.contexts.set(.local, for: "editor")
  var editor = ContextEditor()
  editor.select("editor", in: setup)
  editor.mode = .cloud
  try setup.contexts.set(.off, for: "editor")
  let first = editor.save(in: setup)
  #expect(!first)
  #expect(setup.contextSaveFailed)
  #expect(setup.contexts.modes["editor"] == .off)
  #expect(editor.mode == .off)
  #expect(!editor.canSave)
  editor.mode = .cloud
  let confirmed = editor.save(in: setup)
  #expect(confirmed)
  #expect(!setup.contextSaveFailed)
  #expect(setup.contexts.modes["editor"] == .cloud)
}

@Test @MainActor func choosingACloudModelExplainsExistingAppPermissions() throws {
  let dictionary = temporaryDictionary()
  defer { try? FileManager.default.removeItem(at: dictionary.deletingLastPathComponent()) }
  let setup = VoiceSetup(dictionaryFile: dictionary)
  setup.overrides.language = .en
  #expect(setup.apiNotice(for: .openai) == VoiceModel.openai.apiNotice(setup.text))
  setup.settings = try config("app('chat', {model='apple', context='cloud'})")
  #expect(setup.apiNotice(for: .appleDictation) == nil)
  for model in [VoiceModel.openaiLive, .openai, .groqTurbo, .groqWhisper] {
    let notice = try #require(setup.apiNotice(for: model))
    #expect(notice.contains("text before the cursor"))
    #expect(notice.contains(model == .openaiLive || model == .openai ? "OpenAI" : "Groq"))
  }
  try setup.contexts.set(.off, for: "chat")
  #expect(setup.apiNotice(for: .openai) == VoiceModel.openai.apiNotice(setup.text))
  try setup.contexts.set(.cloud, for: "mail")
  #expect(setup.apiNotice(for: .openai)?.contains("text before the cursor") == true)
}
