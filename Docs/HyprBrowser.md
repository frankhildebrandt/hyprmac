# HyprBrowser

[HyprBrowser 0.1 starten](BrowserGettingStarted.md) · [Systemaufbau](Architecture.md) · [Bedienung](BrowserInteraction.md) · [Command API](Control.md)

HyprBrowser ist eine eigenständige App für Apple Silicon ab macOS 26.
Sie startet mit AppKit und WebKit, auch wenn HyprMac beendet ist. SIP bleibt aktiv.
Dieses Dokument beschreibt das vereinbarte Zielbild und die Reihenfolge der Umsetzung.

## Module in 0.1

| Modul | Aufgabe |
| --- | --- |
| `HyprIPC` | Lokale Sockets, Zugriff und JSON-RPC für die unabhängigen Prozesse |
| `HyprConfig` | Lua einlesen, Tasten prüfen und Änderungen an Dateien beobachten |
| `HyprBrowserControl` | Namen, Parameter und Validierung der Browserbefehle für App, CLI, MCP und Lua |
| `HyprBrowserKit` | Sitzungen, SQLite, Startregeln und Bearbeitung der Befehle |
| `HyprBrowserApp` | Fenster, SwiftUI-Ansichten, WebKit und Abgleich mit der gespeicherten Sitzung |

Die App benötigt weder den HyprMac-Prozess noch dessen Layoutkern. Die erste
Version setzt die Fenster, Profile und normalen Tabs des folgenden Modells um.
Linksammlungen, Pins und eigene Skripte und Stile folgen später.

## Wer besitzt was?

| Objekt | Identität und Zustand |
| --- | --- |
| Browser-Workspace | Stabile UUID, Name, Linksammlung, UserScripts, UserStyles und Website-Daten |
| Browserfenster | Stabile UUID, optional eindeutiger Name, geöffneter Workspace und eigene Ansicht |
| Fenster und Workspace | Geordnete Tabs, lokale Pins und zuletzt ausgewählter Tab |
| Tab | UUID, Adresse, Titel, Herkunfts-Workspace, Pin-Einstellungen und Ladezustand |
| HyprMac | Monitor, nativer Schreibtisch, Tiling-Workspace, Rahmen und gewünschter Fokus |

Ein Browser-Workspace ist ein Profil. Die Schlüssel für die Tab-Sammlung sind
**Fenster-ID und Workspace-ID zusammen**. Zwei Fenster in `work` benutzen
dieselben Website-Daten. Beide können GitHub mit derselben Anmeldung öffnen
und unabhängig navigieren. Wechselt nur das erste Fenster zu `private`,
bleibt die zweite Ansicht bestehen. Bei der Rückkehr stellt das erste Fenster
seine eigene Auswahl wieder her. Ein übergreifender Pin bleibt genau ein Tab
in seinem Ursprungsprofil, sichtbar in allen Workspaces desselben Fensters.

Ein Fenstername ist ein Alias. Umbenennen erhält die ID und die Sammlungen.
Ein Webseitentitel, eine URL oder eine flüchtige macOS-Fensternummer ist kein
Schlüssel für die Wiederherstellung. Ein erneutes Aktivieren öffnet höchstens
ein Fenster mit diesem Namen. Schließen bewahrt die benannte Sitzung.
`autostart` bestimmt, welche definierten Fenster beim Start erscheinen sollen.
`restore` steuert, ob deren letzte Sitzung zurückkehrt.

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
4. AppKit stellt die Fenster bereit. Pro sichtbarem Tab entsteht bei Bedarf
   eine WebView. Ein Browser-Workspace erhält einen persistenten
   [WebKit-Datenspeicher](https://developer.apple.com/documentation/webkit/wkwebsitedatastore)
   mit seiner UUID. Die Zuweisung erfolgt vor dem Erzeugen der WebView.
5. HyprMac kann die Fenster zunächst über seine normale macOS-Integration
   verwalten. Die spätere direkte [Animationsübergabe](Animations.md#zwei-wege-zum-selben-layoutziel)
   verwendet Fenster-ID, Revision, Ziel, gemeinsamen Start, Dauer und Kurve.
   Eine Bewegung hat genau einen Ausführenden. Nach Verbindungsabbruch bleiben
   eigene Fenster und Sitzungen im Browser erreichbar.

## Speicherung und Grenzen

Lua beschreibt Vorgaben. Die Datenbank enthält versionierte Sitzungsdaten und
die Zuordnung von IDs, Tabs und Auswahl. Eine geänderte Startvorgabe ersetzt
keine gespeicherte Sitzung. Änderungen schreiben nur betroffene Datensätze für Index, Fenster und Tabs. Ein unbekanntes Schema oder eine beschädigte Sitzung führt zu einer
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
| HyprMac-Integration | Lua-Kürzel erreichen benannte Fenster, direkte Zuordnung und Animationen werden auf mehreren Monitoren geprüft. |
| Ausbau | [Pins, Smart Folders, Skripte und Speicherregeln](BrowserInteraction.md), Wiederherstellung geschlossener Elemente, benannte Sitzungsstände, lokale Backups, JSON-Export und Import aus Zen und Firefox. |

Die fensterlosen Tests prüfen Modell, Persistenz, Berechtigungsgrenzen am lokalen
Socket und dieselben Befehle über CLI und MCP. Für die spätere Lastmessung
dienen 500 und 1.000 gespeicherte Tabs, Startzeit, Speicherbedarf und Zahl
aktiver WebViews. Jeder sichtbare Systemtest erfordert vorher Franks ausdrückliche
Freigabe für genau diesen Lauf.
