import AVFoundation
import AppKit
import HyprConfig
import Observation
import Speech

@MainActor @Observable package final class VoiceSetup {
  static let config = URL.homeDirectory.appending(path: ".config/hyprvoice/config.lua")
  package var settings = VoiceSettings()
  private let bundle: Bundle
  package var text: AppText { AppText(settings.language, bundle: bundle) }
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

  package init(bundle: Bundle = .main) { self.bundle = bundle }

  func refresh() {
    configured = FileManager.default.fileExists(atPath: Self.config.path)
    trusted = AXIsProcessTrusted()
    microphone = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
  }

  func speechStatus() async {
    let locales = await SpeechTranscriber.installedLocales
    var ready = Set<String>()
    for name in settings.speechLocales {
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
