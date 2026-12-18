import Foundation
import HyprBrowserKit
import HyprConfig
import Testing

@testable import HyprBrowserApp

@Test @MainActor func theBlankTabHasAnEnglishFallback() throws {
  var session = BrowserSession()
  let id = session.newWindow()
  try session.open("about:blank", in: id)
  let window = try session.window(id)
  let scene = BrowserScene(
    window: window, settings: BrowserSettings(), profiles: session.workspaces
  ) { _ in }
  let tab = try #require(window.selectedTab)
  #expect(scene.tabTitle(tab) == "New Tab")
}

@Test @MainActor func theSameSceneChangesLanguageWithoutLosingInput() throws {
  try withCatalog("Browser") { bundle in
    let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: file) }
    var session = BrowserSession()
    let id = session.newWindow()
    try session.open("about:blank", in: id)
    let window = try session.window(id)
    let scene = BrowserScene(
      window: window, settings: BrowserSettings(), profiles: session.workspaces, bundle: bundle
    ) { _ in }
    let tab = try #require(window.selectedTab)
    scene.editing = true
    scene.address = "New Tab 100% %@"
    for (code, title) in [
      ("de", "Neuer Tab"), ("fr", "Nouvel onglet"), ("es", "Nueva pestaña"),
      ("it", "Nuova scheda"), ("en", "New Tab"),
      ("", bundle.localizedString(forKey: "New Tab", value: nil, table: nil)),
    ] {
      let source = code.isEmpty ? "" : "option('language','\(code)')"
      try source.write(to: file, atomically: true, encoding: .utf8)
      try scene.update(
        window: window, settings: BrowserSettings.read(file), profiles: session.workspaces)
      #expect(scene.tabTitle(tab) == title)
      #expect(scene.address == "New Tab 100% %@")
    }
  }
}

@Test func browserMenuCommandsHaveLocalizedTitles() throws {
  try withCatalog("Browser") { bundle in
    let text = AppText(.es, bundle: bundle)
    #expect(text("File") == "Archivo")
    #expect(text("Close Window") == "Cerrar ventana")
    #expect(text("Reload Configuration") == "Recargar configuración")
  }
}

@Test func browserMenuAndToolbarUseTheSameLocalizedModeNames() throws {
  try withCatalog("Browser") { bundle in
    #expect(BrowserMode.vertical.label(AppText(.fr, bundle: bundle)) == "Onglets verticaux")
    #expect(BrowserMode.minimal.label(AppText(.it, bundle: bundle)) == "Barra compatta")
  }
}

@Test @MainActor func failedReloadKeepsDiagnosticTextVerbatim() throws {
  try withCatalog("Browser") { bundle in
    let failure = NSError(
      domain: "Testing", code: 1, userInfo: [NSLocalizedDescriptionKey: "New Tab"])
    let notice = BrowserScene.message(
      for: failure, command: .reloadConfig, text: AppText(.de, bundle: bundle))
    #expect(notice == "Konfiguration konnte nicht geladen werden · New Tab")
  }
}
