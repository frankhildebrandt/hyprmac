# T3 Code über MCP

[HyprBrowser](HyprBrowser.md) · [Command API](Control.md) · [Swift-Schnittstelle](../Sources/HyprT3/T3Client.swift)

Das Swift-Modul `HyprT3` verbindet ein Browserprofil als externen Client
mit T3 Code. Die Gespräche und laufenden Aufträge bleiben bei T3. Dieses
Modul enthält weder Fenster noch einen eigenen Verlaufsspeicher.

## Lokalen Desktop erkennen

Für Web-Threads und die Suche liest
[`T3Desktop.discover(runtimeFile:)`](../Sources/HyprT3/T3Desktop.swift)
`origin` und `pid` aus `~/.t3/userdata/server-runtime.json`. Die Datei
muss regulär sein, dem aktuellen Benutzer gehören, für andere
schreibgeschützt sein und höchstens 16 KiB umfassen. HyprBrowser folgt
keinem symbolischen Link auf die Datei und prüft, ob die PID lebt.
Er akzeptiert ausschließlich `http://127.0.0.1:<Port>` oder
`http://[::1]:<Port>` mit einem Port von 1 bis 65535.

Ein einzelnes öffentliches `GET /.well-known/t3/environment` am selben
Origin muss innerhalb einer Sekunde gültiges JSON mit `environmentId`
und `serverVersion` liefern. Die Antwort ist auf 64 KiB begrenzt.
Die Abfrage folgt keinen Weiterleitungen und sendet weder Cookies noch
Zugangsdaten. Anschließend prüft HyprBrowser die Laufzeitdatei und die
PID erneut. Damit lassen sich veraltete Angaben und Wechsel während der
Abfrage erkennen. Das Verfahren belegt weder die Identität des Programms
noch, welchem Prozess der Port gehört. Es setzt ein vertrauenswürdiges
lokales Benutzerkonto voraus.

HyprBrowser scannt keine Ports, startet keinen Server für T3 und ändert
keine Freigaben oder Einstellungen in T3. Für die Suche gilt ausschließlich
`/mcp` an diesem Origin. Erst ein Klick oder ein ausdrückliches
`browser.t3.connect` fordert Zugriff an. Bei einem Wechsel von Adresse,
PID oder Umgebungs-ID bleiben die bisherige Verbindung und ihr Index
für die neue lokale Suche gesperrt. Der Browser trennt sie nicht von sich aus.

## Verbindung und Anmeldung

Für native T3-Tabs kannst du die **MCP URL** aus **Settings → Sharing & access** der gewünschten
T3-Umgebung übernehmen. Verwende nur vertrauenswürdige Endpunkte mit dem Pfad `/mcp`.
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
und Aussteller `iss` eintreffen. Andere Anfragen an den Port und Rückrufe
mit fremdem `state` weist der Client ab und wartet weiter. Der HTTP-Transport folgt keinen
Weiterleitungen und verwendet weder einen Cookie- noch einen Passwortspeicher.
Die Regeln folgen der [MCP-Autorisierung](https://modelcontextprotocol.io/specification/latest/basic/authorization)
und [RFC 8252](https://www.rfc-editor.org/rfc/rfc8252.html).

Der Zugriffstoken bleibt ausschließlich im Arbeitsspeicher. Nach einem
Abbruch öffnet der Client keine weitere Anmeldung. Hat er den Austausch
des Autorisierungscodes schon begonnen, wartet er noch auf die Antwort,
um einen neu ausgestellten Token widerrufen zu können. Für Austausch und
Widerruf gilt jeweils ein Netzwerk-Timeout von drei Sekunden.

Bis zum Abschluss von `initialize` und `tools/list` gehört ein neuer Token
dem Anmeldeversuch. Scheitert dieser oder wird er abgebrochen, versucht
der Client, genau diesen Token zu widerrufen. Dasselbe gilt bei falschem
Tokentyp oder fehlendem Lesezugriff, sofern ein verwertbarer Token vorliegt.
Geht die Antwort unterwegs verloren oder ist der Token unlesbar, kann der
Client die Freigabe nicht selbst widerrufen.

Bei HTTP 404 für eine bestehende MCP-Sitzung meldet der Client
`disconnected` und behält die OAuth-Freigabe. Mit `await client.canResume`
kann die Oberfläche prüfen, ob diese Freigabe noch für einen erneuten
Verbindungsaufbau vorliegt. Nur dann setzt sie dieselbe Anmeldung mit
demselben Client und etwaigen unbestätigten Aufträgen fort. Ein
ausdrückliches `connect()` startet eine neue MCP-Sitzung ohne die alte
Sitzungs-ID. Dabei wird kein Auftrag wiederholt. Bricht der Benutzer diesen
Wiederaufbau ab oder scheitert er an einem vorübergehenden Verbindungsfehler
oder HTTP 5xx, bleibt `canResume` für einen weiteren Versuch wahr. Eine
gleichzeitige Abmeldung beendet die Freigabe auch in diesem Fall.

Bei HTTP 401 verwirft der Client auch die Freigabe. Nach HTTP 401, nach
`disconnect()` oder einem Neustart ist `canResume` falsch und eine neue
Anmeldung erforderlich.

`disconnect()` bricht laufende Anfragen ab und verwirft die lokale
Sitzung. Der Client versucht auch bei verlorener MCP-Sitzung, die
Freigabe bei T3 zu widerrufen. Bei Netzfehlern oder nach Prozessende
kann sie auf dem Server weiterbestehen. Dort lässt sie sich unter
**Sharing & access** widerrufen.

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
| `threadSummaries(cursor:)` | Liefert Titel, Projekt-ID und geprüften Weblink für Threads aller Projekte der verbundenen Umgebung einschließlich Unteragenten. |
| `read(_:before:)` | Liefert die neueste Seite mit `nil`, ältere Seiten mit `earlierPosition`. Nachrichten stehen chronologisch. |
| `send(_:to:clientRequestID:)` | Prüft die Schreibbarkeit des Threads erneut und sendet eine explizite Textnachricht. |
| `launch(_:in:clientRequestID:)` | Startet einen Thread mit Nachricht im angegebenen Projekt und liefert seine ID. |

Für die lokale Suche fordert der Client über die bestehende Sitzung je
Seite bis zu 100 Einträge an. Suchtext bleibt lokal, Nachrichten werden
nicht abgerufen. Projekttitel liefert `projects(cursor:)`. Folge auch bei
einer leeren Seite dem `nextCursor`. Einträge ohne gültigen Link oder mit
abweichender Thread-ID entfallen. In diesem Fall ist `hasOmissions`
auf der jeweiligen Seite gesetzt. Die anderen Einträge bleiben verfügbar.
Die Abfrage setzt voraus, dass `t3_thread_list` die Option `allProjects`
unterstützt. Sie verwendet keinen Statusfilter.

`T3WebThread(link:)` akzeptiert den [T3-Freigabelink](https://github.com/pingdotgg/t3code/blob/d3aac481d18e1be3e8ba72257161457acef8a833/packages/shared/src/threadLinks.ts#L188-L215)
unter `https://app.t3.codes/threads/<env>/<thread>`, die direkte Webadresse
und reine `t3-thread://v2/<env>/<thread>`-Links. HTTPS-Segmente werden
einmal dekodiert, v2-IDs bleiben unverändert. `T3WebThread(localLink:on:)`
prüft zusätzlich den lokalen Origin. `address(on:)` baut die lokale Route
`/<env>/<thread>` mit einzeln kodierten IDs nur bei bytegenau gleicher
UTF-8-Umgebungs-ID. Fremde Threads entfallen im Suchindex und setzen
`partial`. Parameter und Fragmente aus Eingaben werden abgewiesen.
Eingabe und Ziel sind auf je 16.384 UTF-8-Bytes begrenzt.

Für den von T3 benötigten Titel übernimmt der Client bis zu 72 Zeichen
der ersten nicht leeren Zeile. Die Nachricht selbst bleibt unverändert.

Projekte gehören immer zum konfigurierten Server. Thread-IDs bleiben
getrennt von der Umgebungs-ID. Eine fehlende `environmentID` bezeichnet
den konfigurierten Server. Bei Threads aus verknüpften Umgebungen gibt der
Client die Kennung unverändert an T3 weiter. Prozentzeichen und Doppelpunkte sind Bestandteile der IDs.

Bei laufenden Aufträgen kann die Oberfläche die jüngste Seite erneut lesen
und `thread.status` auswerten. Der Client folgt bei gekürzten Nachrichten
`itemId` und `nextTextOffset`. Bei fehlender Fortsetzung, nach mehr als
128 Fortsetzungen je Nachricht oder bei einer HTTP-Antwort über 8 MiB
scheitert die Anfrage mit `invalidResponse`.

Die Gesprächsrolle `role` folgt dem Nachrichtentyp. Eine Nachricht mit
`role == "user"` kann von einem Agenten stammen. Die optionalen Felder
`createdBy`, `senderThreadID` und `creationSource` beschreiben die von T3
gemeldete Herkunft. T3 kann auch selbst getippte Nachrichten aus einem
externen MCP-Client mit `createdBy == "agent"` und `creationSource == "mcp"`
kennzeichnen. Ohne Absender-Thread lässt sich daraus weder der konkrete
Client noch die Person hinter der Eingabe ableiten.

Zum Schreiben müssen sowohl der zugehörige Toolname als auch der Scope
`orchestration:operate` freigegeben sein. Der Client setzt keine
Berechtigungsstufe und wiederholt Schreibzugriffe nicht. Fehler erscheinen
als `T3Error` oder `CancellationError` ohne fremde Meldungstexte.

## Unbestätigte Aufträge

Für jeden neuen Auftrag erzeugt der Aufrufer eine UUID und übergibt sie
als `clientRequestID` an `send` oder `launch`. Solange `send` nur die
Schreibbarkeit des Threads prüft, hat ein Abbruch oder Lesefehler noch
keine Nachricht ausgelöst. Sobald der
Schreibaufruf begonnen hat, kann T3 den Auftrag bereits angenommen haben.
Eine gültige Quittung bleibt auch bei einem späteren Abbruch erhalten.

Bei fehlender oder unlesbarer Quittung, `orchestration_error`, internen
Fehlern und unklaren MCP-Antworten enthält
`T3Error.unconfirmed(clientRequestID:)` die verwendete UUID.
Als eindeutige Ablehnung durch das Tool erkennt der Client nur die
[T3-Fehlercodes](https://github.com/pingdotgg/t3code/blob/11bf6265d4f81c7c21274c796a63fd4033f9581f/packages/contracts/src/orchestratorMcp.ts#L1204-L1227)
`invalid_request` und `capability_denied` im JSON-Fehlerobjekt
`OrchestratorMcpFailure`. Sie führen zu `requestFailed`. Eine Meldung
im Freitext reicht dafür nicht.

Nach einem unbestätigten Start kann der Aufrufer in derselben Anmeldung
`lookupLaunch(clientRequestID:in:)` mit der ursprünglichen UUID und dem
ursprünglichen Projekt aufrufen. Der Client verwendet den Filter
`clientRequestId` nur, wenn ihn das Eingabeschema von `t3_thread_list`
ausweist. Das [T3-Schema](https://github.com/pingdotgg/t3code/blob/11bf6265d4f81c7c21274c796a63fd4033f9581f/packages/contracts/src/orchestratorMcp.ts#L415-L430)
kann je nach Installation abweichen.

- `found` liefert die gefundene Thread-ID.
- `pendingOrUnknown` bedeutet, dass T3 noch keinen Treffer geliefert hat.
  Der Start kann noch laufen.
- `unsupported` bedeutet, dass die Nachschau fehlt. Der Client sendet in
  diesem Fall keine Listenanfrage.

Bei unklarem Ausgang prüfe die Thread-Liste oder den Verlauf. Nur auf
ausdrücklichen Wunsch darf der Aufrufer den identischen Auftrag mit
derselben UUID erneut senden. Dafür muss er UUID, Nachricht und Ziel im
Kontext desselben Profils, Endpunkts und derselben Anmeldung aufbewahren.
Nach einer neuen Anmeldung kann die Zuordnung bei T3 verloren sein.

## Prüfung ohne Benutzerkonto

`swift test --filter HyprT3Tests` verwendet lokale Testsockets, synthetische
Daten und einen simulierten Browseraufruf. Der Lauf öffnet keine Fenster
und braucht weder eine laufende T3-Instanz noch ein Benutzerkonto. Die
Kompatibilität mit einer konkreten Installation und der tatsächliche
Anmeldedialog bleiben einem gesondert freigegebenen Systemtest vorbehalten.

## Getrennte Prüfung der Web-App

In einer separat freigegebenen Prüfung erreichte ein flüchtiges WebKit-Profil
die lokale Kopplungsseite des laufenden Desktops. Mit einer einmaligen
Lesefreigabe (`orchestration:read`) zeigte die richtige lokale Threadroute
den Titel und die Nachrichtenansicht. Die Testsitzung wurde anschließend
widerrufen und der Widerruf geprüft. Dieser Lauf prüfte die Website.
Er umfasste weder eine echte MCP-Anmeldung noch Schreibaktionen.
