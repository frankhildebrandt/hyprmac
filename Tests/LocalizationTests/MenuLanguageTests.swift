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

@Test func displayChangesShowALocalizedWaitInsteadOfAnError() throws {
  try withCatalog("App") { bundle in
    let text = AppText(.de, bundle: bundle)
    let diagnostics = HostDiagnostics()
    let notices = diagnostics.notices(waitingForDisplays: true, text: text)
    #expect(notices.map(\.title) == ["Warte auf eine stabile Bildschirmkonfiguration"])
    #expect(diagnostics.notices(waitingForDisplays: false, text: text).isEmpty)
  }
}

@Test func reloadErrorsHaveASingleOwnerAndDisappearOnRecovery() {
  var diagnostics = HostDiagnostics(configError: "Invalid language")
  diagnostics.commandFailed(["config.reload"], message: "Invalid language")
  let text = AppText()
  let notices = diagnostics.notices(waitingForDisplays: false, text: text)
  #expect(notices.map(\.title) == ["Configuration error · Invalid language"])
  diagnostics.configError = ""
  #expect(diagnostics.notices(waitingForDisplays: false, text: text).isEmpty)
}

@Test func reloadDoesNotReplaceAnUnrelatedFailure() throws {
  let message = String(repeating: "x", count: 100)
  var diagnostics = HostDiagnostics()
  diagnostics.commandFailed(["desktop.enable", "true"], message: message)
  diagnostics.configError = "Invalid language"
  diagnostics.commandFailed(["config.reload"], message: diagnostics.configError)
  diagnostics.configError = ""
  let notices = diagnostics.notices(waitingForDisplays: false, text: AppText())
  let notice = try #require(notices.first)
  #expect(notices.count == 1)
  #expect(notice.title == "Operation failed · " + String(message.prefix(72)))
  #expect(notice.detail == message)
}
