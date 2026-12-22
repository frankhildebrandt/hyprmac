import AVFoundation
import AppKit
import HyprConfig
import Observation
import Speech

@MainActor @Observable package final class VoiceSetup {
  package var page = VoicePage.general
  package let chat: ChatPlan
  var speechChoices: [String] = []
  static let config = URL.homeDirectory.appending(path: ".config/hyprvoice/config.lua")
  package var settings = VoiceSettings() { didSet { settingsChanged(effective) } }
  package var dictionary: VoiceDictionary { didSet { settingsChanged(effective) } }
  package var overrides = VoiceOverrides() { didSet { settingsChanged(effective) } }
  package var library = ModelLibrary()
  package var proposal: VoiceProposal?
  package var wordEditor: WordDraft?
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
    config.sharingPaused = invalid || dictionary.invalid
    config.overrides = overrides
    config.local.library = library
    config.local.choice = overrides.model
    if let choice = overrides.model, choice.engine == .whisper { config.local.whisperSize = choice }
    if let language = overrides.language { config.language = language }
    return config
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
  var prepared = Set<String>()
  var preparing: String?
  var failed: String?
  var reload: () -> Void = {}

  package init(
    bundle: Bundle = .main, chat: ChatPlan? = nil, dictionaryFile: URL = VoiceDictionary.location
  ) {
    dictionary = VoiceDictionary(file: dictionaryFile)
    self.bundle = bundle
    self.chat = chat ?? ChatPlan()
  }

  func refresh() {
    configured = FileManager.default.fileExists(atPath: Self.config.path)
    trusted = AXIsProcessTrusted()
    microphone = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
  }

  func speechStatus() async {
    let languages = await SpeechTranscriber.supportedLocales
    speechChoices = languages.map { $0.identifier(.bcp47) }
    let locales = await SpeechTranscriber.installedLocales
    var ready = Set<String>()
    for name in effective.speechLocales {
      if let locale = await AppleSpeech.supported(name), locales.contains(locale) {
        ready.insert(name)
      }
    }
    if !Task.isCancelled { prepared = ready }
  }

  func prepare(_ language: String) async {
    guard preparing == nil else { return }
    preparing = language
    failed = nil
    defer { preparing = nil }
    do {
      guard let locale = await AppleSpeech.supported(language) else {
        throw VoiceFailure.speechUnavailable
      }
      let module = SpeechTranscriber(locale: locale, preset: .progressiveTranscription)
      if let download = try await AssetInventory.assetInstallationRequest(supporting: [module]) {
        try await download.downloadAndInstall()
      }
      await speechStatus()
      if !prepared.contains(language) { failed = language }
    } catch { failed = language }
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
