import AppKit
import Foundation
import HyprConfig
import HyprVoice
import SwiftUI
import Testing

@Test func waveformFollowsAudioButReducedMotionStopsTravelAndTheEndsStayQuiet() {
  func bars(_ level: Double, _ time: Double, _ reduced: Bool = false) -> [Double] {
    Waveform.bars(level: level, time: time, reduceMotion: reduced)
  }
  let quiet = bars(0, 0)
  let loud = bars(0.9, 0)
  #expect(loud.count > 30)
  #expect(loud != bars(0.9, 0.3))
  #expect(bars(0.9, 0, true) == bars(0.9, 0.3, true))
  #expect(loud.allSatisfy { $0 > 0 && $0 <= 1 })
  #expect((quiet.max() ?? 1) < 0.3)
  #expect((loud.max() ?? 0) > 0.6)
  #expect((loud.first ?? 1) < 0.25 && (loud.last ?? 1) < 0.25)
}

private let renderBundle = ProcessInfo.processInfo.environment["HYPRVOICE_RENDER_BUNDLE"]
private let renderPath = ProcessInfo.processInfo.environment["HYPRVOICE_RENDER_TEST_DIR"]

@Test(.enabled(if: renderPath != nil), .timeLimit(.minutes(1))) @MainActor
func drawDictationStatesIntoBitmapsWithoutPresentingWindows() async throws {
  let folder = try #require(renderPath)
  let voice = runtime()
  voice.settings = try config("option('locale', 'de-DE')")
  let text = AppText(.de, bundle: renderBundle.flatMap(Bundle.init(path:)) ?? .main)
  let initial = NSApp?.windows.count ?? 0
  func render(_ name: String) throws {
    let hud = VoiceHUD(state: voice.state, text: text) { _ in }
    let bitmap = ImageRenderer(content: hud)
    bitmap.scale = 2
    let image = try #require(bitmap.cgImage)
    #expect(image.width == 976)
    #expect(image.height == 336)
    let data = try #require(
      NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
    try data.write(to: URL(fileURLWithPath: folder).appending(path: name + ".png"))
  }
  try voice.execute(.start)
  let id = try #require(voice.state.dictation.id)
  try await waitForVoice { !voice.state.words.isEmpty }
  try #require(!voice.state.words.isEmpty)
  voice.state.dictation.update("Ich schicke dir den Entwurf gleich nach unserem Gespräch.", for: id)
  try render("dictation")
  try voice.execute(.stop)
  try render("finishing")
  try voice.execute(.cancel)
  voice.state.pending = "Die Vorschau bleibt hier, bis du den Text übernimmst."
  try render("copy")
  try voice.execute(.cancel)
  voice.state.failure = .microphone
  try render("access")
  try voice.execute(.cancel)
  voice.settings = try config("option('locale', 'de-DE') option('model', 'openai-live')")
  try voice.execute(.start, remote: true)
  try render("live-confirmation")
  try voice.execute(.cancel)
  #expect(NSApp?.windows.count ?? 0 == initial)
}

@Test func accessibilityCoordinatesAreConvertedRelativeToThePrimaryDisplay() {
  let top = CGRect(x: 125, y: 120, width: 0, height: 23)
  let above = CGRect(x: -600, y: -440, width: 150, height: 36)
  #expect(OverlayPlacement.appKitRect(top, primaryHeight: 900).minY == 757)
  let converted = OverlayPlacement.appKitRect(above, primaryHeight: 900)
  #expect(converted == CGRect(x: -600, y: 1304, width: 150, height: 36))
}

@Test(.enabled(if: renderPath != nil)) @MainActor
func setupCanBeRenderedBeforeAnyPermissionIsGranted() throws {
  let folder = try #require(renderPath)
  let setup = VoiceSetup(bundle: renderBundle.flatMap(Bundle.init(path:)) ?? .main)
  if let path = renderBundle {
    setup.settings.language = .de
    #expect(Bundle(path: path) != nil)
    #expect(setup.text("Listening") == "Ich höre zu")
  }
  let initial = NSApp?.windows.count ?? 0
  let bitmap = ImageRenderer(
    content: VoicePreferences(setup).background(Color(white: 0.12)).environment(
      \.colorScheme, .dark))
  bitmap.scale = 2
  let image = try #require(bitmap.cgImage)
  #expect(image.width == 1088)
  #expect(image.height > 800 && image.height < 1550)
  let data = try #require(
    NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
  try data.write(to: URL(fileURLWithPath: folder).appending(path: "setup.png"))
  #expect(NSApp?.windows.count ?? 0 == initial)
}

@Test(
  .enabled(if: renderPath != nil), arguments: [VoiceChoice.whisperSmall, .openaiLive, .groqTurbo])
@MainActor
func allVoiceSettingsPagesFitTheSameWindowWithoutLaunchingAnApp(_ model: VoiceChoice) throws {
  let folder = try #require(renderPath)
  let initial = NSApp?.windows.count ?? 0
  let setup = VoiceSetup(bundle: renderBundle.flatMap(Bundle.init(path:)) ?? .main)
  setup.overrides.locale = "de-DE"
  setup.overrides.model = model
  let prefix = model == .whisperSmall ? "" : model.rawValue + "-"
  for language in [AppLanguage.de, .en, .it, .es, .fr] {
    setup.overrides.language = language
    for page in VoicePage.allCases {
      setup.page = page
      let bitmap = ImageRenderer(
        content: VoicePreferences(setup).background(Color(white: 0.12)).environment(
          \.colorScheme, .dark))
      bitmap.scale = 2
      let image = try #require(bitmap.cgImage)
      #expect(image.width == 1088)
      #expect(image.height == 1280)
      let data = try #require(
        NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
      try data.write(
        to: URL(fileURLWithPath: folder).appending(
          component: prefix + language.rawValue + "-" + page.rawValue + ".png"))
    }
  }
  #expect(NSApp?.windows.count ?? 0 == initial)
}
