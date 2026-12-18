import Foundation
import HyprBrowserControl
import HyprBrowserKit

extension BrowserScene {
  package static func message(for error: any Error, command: BrowserCommand?) -> String {
    switch command {
    case .pin where error is PinPageNotReady:
      String(localized: "Warte, bis die Seite geladen ist, und hefte den Tab dann erneut an.")
    case .pin: String(localized: "Der Tab konnte nicht angeheftet werden.")
    case .unpin: String(localized: "Der Pin konnte nicht losgelöst werden.")
    case .configurePin: String(localized: "Die Änderungen am Pin konnten nicht gespeichert werden.")
    case .openPinStart: String(localized: "Die Startseite des Pins konnte nicht geöffnet werden.")
    case .connectT3:
      String(localized: "Prüfe den T3-Endpunkt und trenne eine bestehende Verbindung zuerst.")
    case .openT3:
      String(localized: "Der T3-Link konnte nicht geöffnet werden. Prüfe Umgebung und Thread-ID.")
    case .chooseT3, .threadsT3, .projectsT3, .catalogT3:
      String(localized: "Die Auswahl ist nicht verfügbar. Lade die Projekte erneut.")
    case .sendT3, .launchT3:
      String(
        localized: "Prüfe Ziel, Nachricht und Schreibfreigabe. Die Anfrage wurde nicht gestartet.")
    case .lookupT3, .reviewedT3, .receiptT3, .statusT3, .refreshT3, .earlierT3, .originT3,
      .disconnectT3:
      String(localized: "Prüfe die Verbindung und wähle den T3-Tab in seinem Herkunftsprofil.")
    default: error.localizedDescription
    }
  }
}
