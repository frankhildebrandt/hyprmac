import Foundation
import HyprConfig
import Testing

@testable import HyprMacKit

@Test func menuActionsFallBackToEnglishWithoutAppResources() {
  let menu = MenuActions.entries(desktop: Desktop(), enabled: false, trusted: true)
  #expect(menu.first { $0.args == ["desktop.enable", "true"] }?.title == "Start Tiling")
}

@Test func theLayoutMenuUsesTheSelectedLanguageAndKeepsItsCommands() throws {
  try withCatalog("App") { bundle in
    let titles: [AppLanguage: String] = [
      .de: "Tiling starten", .en: "Start Tiling", .fr: "Démarrer le pavage",
      .es: "Iniciar el mosaico", .it: "Avvia disposizione a mosaico",
    ]
    for (language, title) in titles {
      let text = AppText(language, bundle: bundle)
      let menu = MenuActions.entries(desktop: Desktop(), enabled: false, trusted: true, text: text)
      #expect(menu.first { $0.args == ["desktop.enable", "true"] }?.title == title)
      #expect(text("Missing key") == "Missing key")
    }
    let system = AppText(bundle: bundle)
    #expect(
      system("Start Tiling")
        == bundle.localizedString(forKey: "Start Tiling", value: nil, table: nil))
  }
}
