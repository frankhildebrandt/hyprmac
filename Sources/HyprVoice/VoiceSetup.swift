import AVFoundation
import AppKit
import HyprConfig
import Observation

@MainActor @Observable package final class VoiceSetup {
  package var page = VoicePage.general
  package let chat: ChatPlan
  var speechChoices: [String] = []
  let config: URL
  package var settings = VoiceSettings() { didSet { settingsChanged(effective) } }
  package var dictionary: VoiceDictionary {
    didSet {
      if dictionary.words != oldValue.words || dictionary.invalid != oldValue.invalid {
        effective.pruneUsage()
      }
      settingsChanged(effective)
    }
  }
  package var contexts: ContextRules { didSet { settingsChanged(effective) } }
  package var overrides = VoiceOverrides() { didSet { settingsChanged(effective) } }
  package var library = ModelLibrary()
  package var proposal: VoiceProposal?
  package var wordEditor: WordDraft?
  package var contextSaveFailed = false
  package var fetch: SpeechStorage.Fetch = ModelDownload.fetch
  package internal(set) var downloading: VoiceChoice?
  package internal(set) var received = 0
  package internal(set) var available: Set<VoiceChoice> = []
  package internal(set) var downloadError: VoiceChoice?
  var transfer: Task<Void, Never>?
  var settingsChanged: (VoiceSettings) -> Void = { _ in }
  package var effective: VoiceSettings {
    var config = settings
    config.words = dictionary.words + settings.words
    config.personalContexts = contexts.modes
    config.contextPaused = invalid || contexts.invalid
    config.sharingPaused = invalid || dictionary.invalid
    config.overrides = overrides
    config.local.library = library
    config.local.choice = overrides.model
    if let choice = overrides.model, choice.engine == .whisper { config.local.whisperSize = choice }
    if let language = overrides.language { config.language = language }
    return config
  }
  /// The settings page that explains a damaged file.
  package var faultyPage: VoicePage? {
    if dictionary.invalid { return .dictionary }
    if contexts.invalid { return .fieldContext }
    return invalid ? .general : nil
  }
  package func resetOverrides() { overrides = VoiceOverrides() }
  let bundle: Bundle
  package var text: AppText { AppText(effective.language, bundle: bundle) }
  var configured = false
  private var installError: String?
  var configError: String?
  var invalid: Bool { configError != nil }
  package var trusted = false {
    didSet { if trusted != oldValue { accessChanged() } }
  }
  var accessChanged: () -> Void = {}
  package var viaHyprMac = false
  package var hasAccess: Bool { trusted || viaHyprMac }
  package var observeOption: Bool { trusted && !viaHyprMac && settings.rightOption }
  var microphone = false
  var prepared: [AppleSpeech: Set<String>] = [:]
  var preparing: AppleSpeech?
  var failed: String?
  var reload: () -> Void = {}

  package init(
    bundle: Bundle = .main, chat: ChatPlan? = nil, dictionaryFile: URL = VoiceDictionary.location,
    config: URL = .homeDirectory.appending(path: ".config/hyprvoice/config.lua")
  ) {
    self.config = config
    dictionary = VoiceDictionary(file: dictionaryFile)
    contexts = ContextRules(
      file: dictionaryFile.deletingLastPathComponent().appending(path: "field-context.json"))
    self.bundle = bundle
    self.chat = chat ?? ChatPlan()
  }

  func refresh() {
    configured = FileManager.default.fileExists(atPath: config.path)
    trusted = AXIsProcessTrusted()
    microphone = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
  }

  package var configNotice: String? {
    configError.map { text("Invalid configuration") + " · " + $0 }
  }

  /// Without the template there is no Lua file whose content could be wrong.
  package var installNotice: String? {
    configured
      ? nil
      : installError.map { text("Could not create ~/.config/hyprvoice/config.lua.") + " " + $0 }
  }

  package func configure() {
    installError = nil
    if !FileManager.default.fileExists(atPath: config.path) {
      do {
        guard let template = bundle.url(forResource: "voice", withExtension: "lua") else {
          throw CocoaError(.fileNoSuchFile)
        }
        try VoiceSettings.install(template, at: config)
        reload()
      } catch {
        installError = error.localizedDescription
      }
    } else {
      NSWorkspace.shared.activateFileViewerSelecting([config])
    }
    refresh()
  }

  func allowMicrophone() async {
    if AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
      _ = await AVCaptureDevice.requestAccess(for: .audio)
    } else {
      privacy("Microphone")
    }
    refresh()
  }

  func allowAccessibility() {
    _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
  }

  private func privacy(_ panel: String) {
    if let url = URL(
      string: "x-apple.systempreferences:com.apple.preference.security?Privacy_\(panel)")
    {
      NSWorkspace.shared.open(url)
    }
  }
}
