import HyprConfig
import HyprT3
import Testing

@testable import HyprBrowserApp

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
