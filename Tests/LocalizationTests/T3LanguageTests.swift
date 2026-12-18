import Foundation
import HyprBrowserControl
import HyprBrowserKit
import HyprConfig
import HyprT3
import Testing

@testable import HyprBrowserApp

@Test @MainActor func invalidLocalLocationUsesTheTranslatedT3Notice() throws {
  let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: file) }
  let browser = try BrowserController(store: BrowserStore(file: file))
  try browser.execute(["browser.window.activate", "Docs"])
  let desktop = try #require(
    T3Desktop(origin: "http://127.0.0.1:62134", environmentID: "env", pid: 1))
  let address = "http://127.0.0.1:62134/env/task?prompt=example"
  do {
    try browser.execute(["browser.location.open", "Docs", "new", address], desktop: desktop)
    Issue.record("A new navigation must reject thread parameters")
  } catch {
    #expect(error.localizedDescription == "Invalid local T3 thread link")
    try withCatalog("Browser") { bundle in
      let text = AppText(.de, bundle: bundle)
      #expect(
        BrowserScene.message(for: error, command: .openLocation, text: text)
          == "Der T3-Link konnte nicht geöffnet werden. Prüfe Umgebung und Thread-ID.")
    }
  }
}

@Test func missingT3DesktopHasActionableInstructionsInEveryLanguage() throws {
  try withCatalog("Browser") { bundle in
    for (language, instruction) in [
      (AppLanguage.de, "Starte T3 Code auf diesem Mac und versuche es erneut."),
      (.en, "Start T3 Code on this Mac and try again."),
      (.es, "Inicia T3 Code en este Mac y vuelve a intentarlo."),
      (.it, "Avvia T3 Code su questo Mac e riprova."),
      (.fr, "Démarrez T3 Code sur ce Mac et réessayez."),
    ] {
      let text = AppText(language, bundle: bundle)
      for command in [BrowserCommand.openWebT3, .openLocation] {
        #expect(
          BrowserScene.message(for: T3DesktopUnavailable(), command: command, text: text)
            == instruction)
      }
    }
  }
}

@Test func t3DeliveryMessagesDistinguishConfirmationFromUncertainty() throws {
  try withCatalog("Browser") { bundle in
    let text = AppText(.fr, bundle: bundle)
    #expect(
      text("Delivery confirmed. Refresh the history for new replies.").hasPrefix("Envoi confirmé."))
    #expect(
      text("Delivery unconfirmed. Check the history before sending again.").hasPrefix(
        "Envoi non confirmé."))
  }
}

@Test func threadStateLabelsLeaveTheProtocolValueIntact() throws {
  try withCatalog("Browser") { bundle in
    let text = AppText(.de, bundle: bundle)
    for (status, title) in [("running", "Läuft"), ("idle", "Bereit"), ("custom", "custom")] {
      let thread = T3Thread(
        id: T3ThreadID(environmentID: nil, threadID: "test"), title: "Test", status: status,
        readOnly: false)
      #expect(thread.statusLabel(text) == title)
      #expect(thread.status == status)
    }
  }
}

@Test func t3ThreadSuggestionsKeepProjectNamesVerbatimInAllLanguages() throws {
  try withCatalog("Browser") { bundle in
    for (language, title) in [
      (AppLanguage.de, "T3 Code · Projekt 100% %@"), (.en, "T3 Code · Project 100% %@"),
      (.es, "T3 Code · Proyecto 100% %@"), (.it, "T3 Code · Progetto 100% %@"),
      (.fr, "T3 Code · Projet 100% %@"),
    ] {
      let text = AppText(language, bundle: bundle)
      #expect(text("T3 Code · Project %@", "100% %@") == title)
    }
  }
}

@Test func incompleteThreadSearchIsExplainedInEveryLanguage() throws {
  try withCatalog("Browser") { bundle in
    for (language, warning) in [
      (AppLanguage.de, "In den Ergebnissen können Threads fehlen."),
      (.en, "Some threads may be missing from the results."),
      (.es, "Es posible que falten hilos en los resultados."),
      (.it, "Alcuni thread potrebbero mancare dai risultati."),
      (.fr, "Certains fils peuvent manquer dans les résultats."),
    ] {
      let text = AppText(language, bundle: bundle)
      #expect(text("Some threads may be missing from the results.") == warning)
    }
  }
}
