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
