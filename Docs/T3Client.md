# T3 Code über MCP

[HyprBrowser](HyprBrowser.md) · [Command API](Control.md) · [Swift-Schnittstelle](../Sources/HyprT3/T3Client.swift)

Das Swift-Modul `HyprT3` verbindet ein Browserprofil als externen Client
mit T3 Code. Die Gespräche und laufenden Aufträge bleiben bei T3. Dieses
Modul enthält weder Fenster noch einen eigenen Verlaufsspeicher.

## Verbindung und Anmeldung

Übernimm die **MCP URL** aus **Settings → Sharing & access** der gewünschten
T3-Umgebung. Verwende nur vertrauenswürdige Endpunkte mit dem Pfad `/mcp`.
Erlaubt sind HTTPS und lokales HTTP auf `localhost`, `127.0.0.1` oder
`[::1]`. Benutzerinformationen, URL-Parameter und Fragmente sind ausgeschlossen.
Die [Anleitung von T3](https://t3.codes/docs/outside-agents) beschreibt die
Freigabestufen und die Verwaltung verbundener Anwendungen.

Der Aufrufer hält pro Profil-UUID und Endpunkt eine eigene Instanz von
`T3MCPClient`. Der Konstruktor prüft die URL lokal. Erst ein ausdrücklich
ausgelöstes `connect()` startet die Anmeldung. Die übergebene Funktion
`openBrowser` öffnet hierzu auf dem MainActor die Systemanmeldung und
meldet per Bool, ob das Öffnen gelang. Die Anmelde-URL darf nicht in den
Tabverlauf, in Statusmeldungen oder in Protokolle übernommen werden.

Der Client prüft die Metadaten der geschützten Ressource und des
Autorisierungsservers gegen die konfigurierte T3-Adresse. Er registriert
einen öffentlichen Client mit dynamischem IPv4-Loopback-Port und verwendet
den Autorisierungscode mit PKCE (S256). Der Rückruf muss innerhalb von
drei Minuten am registrierten Host, Port und Pfad mit passendem `state`
und Aussteller `iss` eintreffen. Der HTTP-Transport folgt keinen
Weiterleitungen und verwendet weder einen Cookie- noch einen Passwortspeicher.
Die Regeln folgen der [MCP-Autorisierung](https://modelcontextprotocol.io/specification/latest/basic/authorization)
und [RFC 8252](https://www.rfc-editor.org/rfc/rfc8252.html).

Der Zugriffstoken bleibt ausschließlich im Arbeitsspeicher. `disconnect()`
bricht laufende Anfragen ab, verwirft die lokale Sitzung und versucht,
den Token bei T3 zu widerrufen. Bei einem Netzwerkfehler oder nach Ende
des Prozesses kann die Freigabe auf dem Server weiterbestehen. Sie lässt
sich unter **Sharing & access** widerrufen. Nach Ablauf der Sitzung oder
einem Neustart ist eine neue ausdrückliche Anmeldung erforderlich.

## Lesen und Schreiben

Der Client nutzt die sitzungsbasierte Variante von
[Streamable HTTP](https://modelcontextprotocol.io/specification/2025-06-18/basic/transports)
mit MCP-Version `2025-06-18`, JSON oder SSE. Nach `initialize` und
`notifications/initialized` ermittelt `tools/list` die verfügbaren Werkzeuge.
Die Implementierung orientiert sich am öffentlichen T3-Serverstand
[11bf6265](https://github.com/pingdotgg/t3code/blob/11bf6265d4f81c7c21274c796a63fd4033f9581f/apps/server/src/mcp/McpHttpServer.ts)
und dessen [OAuth-Implementierung](https://github.com/pingdotgg/t3code/blob/11bf6265d4f81c7c21274c796a63fd4033f9581f/apps/server/src/auth/McpOAuth.ts).

| Aufruf | Verhalten |
| --- | --- |
| `projects(cursor:)` | Liefert Projekte des konfigurierten Endpunkts. Starte mit `nil`, nutze danach `nextCursor` bis zum Ende der Liste. |
| `threads(project:cursor:)` | Listet Threads eines expliziten Projekts samt Unteragenten, Status und `readOnly`. |
| `read(_:before:)` | Liefert die neueste Seite mit `nil`, ältere Seiten mit `earlierPosition`. Nachrichten stehen chronologisch. |
| `send(_:to:)` | Prüft die Schreibbarkeit des Threads erneut und sendet eine explizite Textnachricht. |
| `launch(_:in:)` | Startet einen Thread mit Nachricht im angegebenen Projekt und liefert seine ID. |

Für den von T3 benötigten Titel übernimmt der Client bis zu 72 Zeichen
der ersten nicht leeren Zeile. Die Nachricht selbst bleibt unverändert.

Projekt- und Thread-IDs bleiben getrennt von der Umgebungs-ID. Eine
fehlende `environmentID` bezeichnet den konfigurierten Server. Bei explizit
angegebenen verknüpften Umgebungen gibt der Client die Kennung unverändert
an T3 weiter. Prozentzeichen und Doppelpunkte sind Bestandteile der IDs.

Bei laufenden Aufträgen kann die Oberfläche die jüngste Seite erneut lesen
und `thread.status` auswerten. Der Client folgt bei gekürzten Nachrichten
`itemId` und `nextTextOffset`. Bei fehlender Fortsetzung, nach mehr als
128 Fortsetzungen je Nachricht oder bei einer HTTP-Antwort über 8 MiB
scheitert die Anfrage mit `invalidResponse`.

Zum Schreiben müssen sowohl der zugehörige Toolname als auch der Scope
`orchestration:operate` freigegeben sein. Der Client setzt keine
Berechtigungsstufe und wiederholt Schreibzugriffe nicht. Eine verlorene
Antwort kann bedeuten, dass der Auftrag bereits angenommen wurde. Prüfe
vor erneutem Senden die Thread-Liste oder den Verlauf. Fehler erscheinen
als `T3Error` oder `CancellationError` ohne fremde Meldungstexte.

## Prüfung ohne Benutzerkonto

`swift test --filter HyprT3Tests` verwendet lokale Testsockets, synthetische
Daten und einen simulierten Browseraufruf. Der Lauf öffnet keine Fenster
und braucht weder eine laufende T3-Instanz noch ein Benutzerkonto. Die
Kompatibilität mit einer konkreten Installation und der tatsächliche
Anmeldedialog bleiben einem gesondert freigegebenen Systemtest vorbehalten.
