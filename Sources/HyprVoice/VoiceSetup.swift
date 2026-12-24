import AVFoundation
import AppKit
import HyprConfig
import Observation

@MainActor @Observable package final class VoiceSetup {
  package var page = VoicePage.general
  package let chat: ChatPlan
  var speechChoices: [String] = []
  static let config = URL.homeDirectory.appending(path: ".config/hyprvoice/config.lua")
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
  var invalid = false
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
    bundle: Bundle = .main, chat: ChatPlan? = nil, dictionaryFile: URL = VoiceDictionary.location
  ) {
    dictionary = VoiceDictionary(file: dictionaryFile)
    contexts = ContextRules(
      file: dictionaryFile.deletingLastPathComponent().appending(path: "field-context.json"))
    self.bundle = bundle
    self.chat = chat ?? ChatPlan()
  }

  func refresh() {
    configured = FileManager.default.fileExists(atPath: Self.config.path)
    trusted = AXIsProcessTrusted()
    microphone = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
  }

  func configure() {
    if !FileManager.default.fileExists(atPath: Self.config.path) {
      do {
        guard let template = bundle.url(forResource: "voice", withExtension: "lua") else {
          throw CocoaError(.fileNoSuchFile)
        }
        try VoiceSettings.install(template, at: Self.config)
        reload()
      } catch {
        invalid = true
      }
    } else {
      NSWorkspace.shared.activateFileViewerSelecting([Self.config])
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
