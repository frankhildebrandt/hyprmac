# HyprBrowser

[HyprBrowser starten](BrowserGettingStarted.md) · [Systemaufbau](Architecture.md) · [Bedienung](BrowserInteraction.md) · [Command API](Control.md)

HyprBrowser ist eine eigenständige App für Apple Silicon ab macOS 26.
Sie startet mit AppKit und WebKit, auch wenn HyprMac beendet ist. SIP bleibt aktiv.
Dieses Dokument beschreibt das vereinbarte Zielbild und die Reihenfolge der Umsetzung.

## Module

| Modul | Aufgabe |
| --- | --- |
| `HyprIPC` | Lokale Sockets, Zugriff und JSON-RPC für die unabhängigen Prozesse |
| `HyprConfig` | Lua einlesen, Tasten prüfen und Änderungen an Dateien beobachten |
| `HyprBrowserControl` | Namen, Parameter und Validierung der Browserbefehle für App, CLI, MCP und Lua |
| [`HyprT3`](T3Client.md) | MCP und OAuth für eine Verbindung je Profil |
| `HyprBrowserKit` | Sitzungen, SQLite, Startregeln und Bearbeitung der Befehle |
| `HyprBrowserApp` | Fenster, SwiftUI-Ansichten, WebKit und Abgleich mit der gespeicherten Sitzung |

Die App benötigt weder den HyprMac-Prozess noch dessen Layoutkern.
Linksammlungen und eigene Skripte und Stile folgen später.

## Wer besitzt was?

| Objekt | Identität und Zustand |
| --- | --- |
| Browser-Workspace | Stabile UUID, Name und Website-Daten |
| Browserfenster | Stabile UUID, optional eindeutiger Name, geöffneter Workspace und eigene Ansicht |
| Fenster und Workspace | Geordnete eigene Tabs, lokale Auswahl und optional die ID eines ausgewählten fensterweiten Pins aus einem anderen Profil |
| Tab | UUID, typisierter Inhalt und optional ein Pin mit Herkunftsprofil, Bereich und Entladezustand |
| HyprMac | Monitor, nativer Schreibtisch, Tiling-Workspace, Rahmen und gewünschter Fokus |

Ein Browser-Workspace ist ein Profil. Die Schlüssel für die Tab-Sammlung sind
**Fenster-ID und Workspace-ID zusammen**. Zwei Fenster in `work` benutzen
dieselben Website-Daten. Beide können GitHub mit derselben Anmeldung öffnen
und unabhängig navigieren. Wechselt nur das erste Fenster zu `private`,
bleibt die zweite Ansicht bestehen. Bei der Rückkehr stellt das erste Fenster
seine eigene Auswahl wieder her.

Ein [Pin](BrowserInteraction.md#angeheftete-tabs) bleibt im Datensatz seines
Tabs. Für die Anzeige stellt das Fenster die fensterweiten Pins aus seinen
Sammlungen vor die lokalen Pins und normalen Tabs des aktiven Profils.
So bleibt jede ID eindeutig. Die Auswahl eines fensterweiten Pins aus
einem anderen Profil überlagert die lokale Auswahl, bis der Benutzer einen
anderen Tab wählt oder der Pin dort nicht mehr verfügbar ist.

Ein Fenstername ist ein Alias. Umbenennen erhält die ID und die Sammlungen.
Ein Webseitentitel, eine URL oder eine flüchtige macOS-Fensternummer ist kein
Schlüssel für die Wiederherstellung. Ein erneutes Aktivieren öffnet höchstens
ein Fenster mit diesem Namen. Schließen bewahrt die benannte Sitzung.
`autostart` bestimmt, welche definierten Fenster beim Start erscheinen sollen.
`restore` steuert, ob deren letzte Sitzung zurückkehrt.

## Native Tabs

[`BrowserTab.Content`](../Sources/HyprBrowserKit/BrowserTab.swift) unterscheidet
eine Webseite mit Adresse und Titel von einer T3-Referenz. Ein T3-Tab
verwendet SwiftUI in allen vier Ansichten. Der Browser wertet den Link
nur bei einer bestätigten Eingabe oder einem [Befehl](Control.md#t3-code)
aus. WebKit erhält für diesen Tab weder WebView noch Datenspeicher.
Webnavigation und Weiterleitungen können keine T3-Aktionen anfordern.

Die Verbindung gehört zum Profil. Native T3-Aktionen laufen asynchron, pro Profil
höchstens einer gleichzeitig. Die Antwort gehört zur ursprünglichen
Tab-ID und Verbindung. Nach dem Entladen kann sie keine andere Ansicht
überschreiben. Der [Schnellstart](BrowserGettingStarted.md#t3-code-öffnen)
erklärt Anmeldung und Bedienung.

### Threadsuche und Web-Tabs

Für die Web-App und die Suche prüft HyprBrowser den
[laufenden T3-Desktop](T3Client.md#lokalen-desktop-erkennen) außerhalb
des MainActors. Ein IPC-Aufruf wartet auf seiner Client-Queue höchstens
zwei Sekunden auf die Erkennung. Die Antwort zum Öffnen enthält erst
dann eine Tab-ID, wenn das Modell die Änderung übernommen hat. Vor dem
Öffnen müssen Fenster-ID, Profil, Auswahl und Pin noch zum Auftrag passen.
Ändert die Seite während der Erkennung selbst ihre Adresse, darf HyprBrowser
sie nicht mehr ersetzen. Das Öffnen in einem neuen Tab bleibt möglich.
Schließen, ein neuer Entwurf oder ein neuerer Navigationsauftrag verwerfen
die ausstehende Navigation.

Beim Öffnen der Adressleiste oder bei einer Suchanfrage kann HyprBrowser
den Index im Arbeitsspeicher einmal pro Minute aktualisieren. Dafür
muss die MCP-Freigabe des aktiven Profils zur lokalen Adresse, Prozess-ID
und Umgebungs-ID passen. Eine entfernte native Verbindung bleibt bestehen
und erhält keine Suchanfrage. Der separate Lesezugriff über die passende
MCP-Sitzung lädt je bis zu zehn Seiten mit Projekten und Threads, auch
nach leeren Seiten. Bei ausgelassenen Links, einer nicht fortschreitenden
Seitenfolge oder weiteren Seiten nach dem Limit weist `@t3` auf mögliche
Lücken hin. Der Suchtext bleibt lokal. Der Index enthält nur
Thread- und Projektmetadaten. Sitzungsverlust und Trennen machen den Index
und seine Schlüssel ungültig. Native Befehle bleiben während des Ladens
verfügbar.

Ein bestätigter Treffer öffnet die lokale Originalroute in einem normalen
WebKit-Tab. Der Browser verwendet nur Tabs derselben lokalen Adresse im
Zielfenster und aktiven Profil wieder. Wie bei anderen Webseiten gehören
Seitentitel und Adresse zur Browsersitzung. Bestehende Seiten und gespeicherte
Adressen bleiben unverändert. MCP-Freigabe und Website-Kopplung sind getrennt.

## Weg vom Tastendruck zur Seite

1. Menü, Lua-Binding, CLI oder MCP senden dieselbe Aktion. Die CLI leitet
   `browser.*` direkt an den privaten Browser-Socket. Beide Apps besitzen
   eigene Server, Sperrdateien, Konfigurationen und Lebenszyklen.
2. Der Browser prüft Ziel und Parameter. Sein Modell verarbeitet Änderungen
   seriell mit stabilen IDs. Eine ungültige Aktion lässt die Sitzung unverändert.
3. SQLite speichert die logische Änderung transaktional. Die Oberfläche
   gleicht danach offene Fenster, sichtbare Tabs und ausgewählte Ansicht ab.
   WebKit-Ereignisse tragen die Tab-ID, damit eine späte Rückmeldung nicht die
   gerade ausgewählte Seite überschreibt.
4. AppKit stellt die Fenster bereit. Für den ausgewählten Web-Tab entsteht bei
   Bedarf eine WebView. Ein Browser-Workspace erhält einen persistenten
   [WebKit-Datenspeicher](https://developer.apple.com/documentation/webkit/wkwebsitedatastore)
   mit seiner UUID. Der `PagePool` wählt vor dem Erzeugen der WebView
   stets den Speicher des Herkunftsprofils. Das gilt auch beim ersten
   Laden eines Pins nach Entladen oder Neustart. Die Tab-ID bleibt der
   Schlüssel für dieselbe WebView, solange diese geladen ist.
5. HyprMac kann die Fenster zunächst über seine normale macOS-Integration
   verwalten. Die spätere direkte [Animationsübergabe](Animations.md#zwei-wege-zum-selben-layoutziel)
   verwendet Fenster-ID, Revision, Ziel, gemeinsamen Start, Dauer und Kurve.
   Eine Bewegung hat genau einen Ausführenden. Nach Verbindungsabbruch bleiben
   eigene Fenster und Sitzungen im Browser erreichbar.

## Navigation angehefteter Tabs

Bei einer vorhandenen WebView prüft die gemeinsame Befehlsverarbeitung
vor dem ersten Anheften, ob die gespeicherte und die angezeigte Adresse
zur bestätigten Hauptseite gehören. WebKit meldet einen Dokumentwechsel
über [`didCommit`](https://developer.apple.com/documentation/webkit/wknavigationdelegate/webview%28_%3Adidcommit%3A%29).
Die zugehörige [`WKNavigation`](https://developer.apple.com/documentation/webkit/wknavigation)
ordnet verspätete Rückmeldungen dem jeweiligen Ladevorgang zu.
Für Sprünge innerhalb des Dokuments und die direkte Wiederaufnahme eines
Verlaufseintrags kann die WebView die erwartete Adresse ohne neuen
Ladevorgang anzeigen. Ein erneuter Sprung auf denselben Anker, auch
auf ein leeres `#`, behält das angezeigte Dokument. Sobald WebKit einen
neuen Ladevorgang meldet, wartet das Anheften wieder auf die Bestätigung.

Zum Öffnen externer Tabs genügt der Typ der
[`WKNavigationAction`](https://developer.apple.com/documentation/webkit/wknavigationaction)
allein nicht. Ein Skript in einer getrennten
[`WKContentWorld`](https://developer.apple.com/documentation/webkit/wkcontentworld)
merkt sich im Quellframe das genaue Ziel eines
[vertrauenswürdigen Klicks](https://developer.mozilla.org/en-US/docs/Web/API/Event/isTrusted).
Die Abfrage im Policy-Callback verbraucht diesen Nachweis genau einmal.
Der Vergleich verwendet für beide Adressen die URL-Kodierung von Foundation.
So bleibt etwa `filter[state]=open` als Linkziel gültig, ohne kodierte
Trennzeichen zu dekodieren oder Parameter zu verändern.
Sie prüft auch, ob die Seite den Klick abgebrochen oder das Ziel verändert hat.
Ohne auswertbaren Nachweis öffnet der Pin keinen externen Tab.
Die [Navigationsregeln](BrowserInteraction.md#links-und-anmeldung) schützen
die Auswahl, das Profil und die gespeicherte Adresse. Sie sind kein
Netzwerkfilter. WebKit kann eine Weiterleitung bereits angefragt haben,
bevor HyprBrowser die Antwort ablehnt.

## Speicherung und Grenzen

Lua beschreibt Vorgaben. Die Datenbank enthält versionierte Sitzungsdaten und
die Zuordnung von IDs, Tabs und Auswahl. Beim ersten Anheften wechselt die
[Browser-Sitzung](Persistence.md#browser-sitzung) auf Schema 2.
Änderungen schreiben nur betroffene Datensätze für Index, Fenster und Tabs.
Ein unbekanntes Schema oder eine beschädigte Sitzung führt zu einer
verständlichen Fehlermeldung. Die Originaldaten bleiben für die Diagnose erhalten.

Cookies, Local Storage, IndexedDB und Caches verwaltet die Engine je Workspace.
HyprBrowser kopiert sie weder in die Sitzung noch in Statusantworten. Beim
Wechsel der Engine erhält derselbe Workspace einen eigenen Speicher für diese
Engine. Ein erneutes Anmelden kann erforderlich sein. Sitzungswiederherstellung
garantiert weder ungespeicherte Formulare noch eine laufende Webanwendung.

Der Modellkern kennt keine AppKit- oder WebKit-Typen. Die erste Anbindung
kapselt WebKit. Die Schnittstelle wächst mit tatsächlich benötigten
Operationen. Für Chromium ist [CEF](https://github.com/chromiumembedded/cef)
der Kandidat. Für Gecko ist ein gesonderter macOS-Machbarkeitstest nötig.
[GeckoView](https://source.firefox.dev/docs/mobile/android/geckoview/index.html)
richtet sich an Android. Geplant sind eine Standard-Engine, Workspace-Vorgaben
und gezielte Ausnahmen pro Domain oder Tab.

## Etappen und Abnahme

| Etappe | Prüfkriterium |
| --- | --- |
| Gemeinsames IPC | Zwei lokale Server laufen unabhängig. Bestehende HyprMac-Befehle bleiben kompatibel. |
| Sitzungskern | Zwei benannte Fenster behalten nach Wechsel, Schließen und Neustart je Workspace ihre eigenen Tabs. |
| HyprBrowser 0.1 | Eigenes App-Bundle, WebKit, Adressleiste, Tabs, Workspaces, SQLite, Lua mit Live Reload, CLI und MCP. Der Browser funktioniert ohne Window Manager. |
| Pins | Profilgebundene und fensterweite Pins verwenden auch nach dem Entladen und Neustart ihr Herkunftsprofil. |
| HyprMac-Integration | Lua-Kürzel erreichen benannte Fenster, direkte Zuordnung und Animationen werden auf mehreren Monitoren geprüft. |
| Ausbau | [Smart Folders und Speicherregeln](BrowserInteraction.md), Skripte, Wiederherstellung geschlossener Elemente, benannte Sitzungsstände, lokale Backups, JSON-Export und Import aus Zen und Firefox. |

Die fensterlosen Tests prüfen Modell, Persistenz, Berechtigungsgrenzen am lokalen
Socket und dieselben Befehle über CLI und MCP. Für die spätere Lastmessung
dienen 500 und 1.000 gespeicherte Tabs, Startzeit, Speicherbedarf und Zahl
aktiver WebViews. Jeder sichtbare Systemtest erfordert vorher Franks ausdrückliche
Freigabe für genau diesen Lauf.

### Separater WebKit-Test für Pins

`swift test` überspringt `webKitPinNavigation()`. Erst nach Franks
ausdrücklicher Zustimmung für den einzelnen Lauf darf
`python3 scripts/test-browser-pins.py` den Test aktivieren. Das Skript
baut die Tests, startet zwei lokale HTTP-Server auf `127.0.0.1` und zeigt
ein nicht aktivierendes Hilfsfenster mit 360 × 160 Punkten. Maus- und
Eingabetastenereignisse gehen direkt an die Test-WebView. Der Test
verwendet temporäre SQLite-Dateien und nicht persistente WebKit-Speicher.

Die 14 Fälle prüfen Klick und Eingabetaste mit und ohne `target="_blank"`,
Mittelklick, Sonderzeichen in Linkzielen, Umleitungen nach GET und POST,
synthetische Klicks, Pop-ups sowie abgebrochene und umgeschriebene Links.
Nach einer Umleitung und nach wiederholten Sprüngen auf `#usage` oder
`#` prüft der Test auch Änderungen an Titel und Verlauf. Ein Fall deckt
das Loslösen des Pins ab.
Nur dieser separate Lauf prüft das Zusammenspiel mit echten WebKit-Rückrufen.
