import Foundation
import HyprBrowserApp
import HyprBrowserKit
import HyprConfig
import Testing

@Test @MainActor func pinHintsPreserveProfileNamesInTranslatedSentences() throws {
  try withCatalog("Browser") { bundle in
    let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: file) }
    try "option('language','fr')".write(to: file, atomically: true, encoding: .utf8)
    var session = BrowserSession()
    let id = session.newWindow()
    try session.createWorkspace("New Tab %@ 100%")
    try session.switchWorkspace("New Tab %@ 100%", in: id)
    let tab = try session.open("work.example/home", in: id)
    try session.pin(tab, in: id, scope: .window)
    let scene = BrowserScene(
      window: try session.window(id), settings: try BrowserSettings.read(file),
      profiles: session.workspaces, bundle: bundle
    ) { _ in }
    let hint = try #require(scene.pinNavigationHint)
    #expect(hint.contains("le profil « New Tab %@ 100% »"))
  }
}

@Test func closeWarningsDistinguishOnePinFromSeveral() throws {
  try withCatalog("Browser") { bundle in
    let text = AppText(.it, bundle: bundle)
    #expect(text("One pinned tab will be lost.") == "Perderai una scheda in evidenza.")
    #expect(text("%@ pinned tabs will be lost.", "12") == "Perderai 12 schede in evidenza.")
  }
}

@Test @MainActor func pendingNoticesCanBeRedisplayedInANewLanguage() throws {
  try withCatalog("Browser") { bundle in
    let failure = NSError(domain: "Testing", code: 1)
    func notice(_ language: AppLanguage) -> String {
      BrowserScene.message(for: failure, command: .pin, text: AppText(language, bundle: bundle))
    }
    #expect(notice(.fr) == "Impossible d’épingler l’onglet.")
    #expect(notice(.es) == "No se ha podido fijar la pestaña.")
  }
}
