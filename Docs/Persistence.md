# Persistenz und Wiederherstellung

[Übersicht](../README.md) · [Workspaces](Workspaces.md) · [Synchronisation](Synchronization.md)

HyprMac speichert die Anordnung des Desktops. [HyprBrowser](HyprBrowser.md#speicherung-und-grenzen)
verwaltet seine Sitzungen selbst. Ein Neustart des Window Managers beendet
weder Shells noch Browserfenster.

## Zwei Neustartfälle

| Zustand | Nur HyprMac startet neu | macOS startet neu |
| --- | --- | --- |
| Workspaces | Namen, Monitore und Fenster bleiben | Namen und Monitore bleiben, die Fenster fehlen zunächst |
| Layouts | Beide Layouts kehren vollständig zurück | Aktives Layout und Anteil des Hauptfensters bleiben, die Anordnung entsteht neu |
| Fenster | Offene Fenster erhalten ihren Platz zurück | HyprMac erkennt sie neu und wendet die Regeln an |
| Laufende Aktionen | Animationen, Mausinteraktionen und offene Aufträge entfallen | Entfallen ebenfalls |

Nach einem Neustart von macOS lassen sich fremde Fenster nicht wiedererkennen.
Ein Titel wie „README.md“ identifiziert kein Fenster eindeutig.

## Gespeicherter Zustand

HyprMac schreibt `~/.hyprmac/state.json` als versionierte JSON-Datei. Lua
beschreibt Vorgaben und Regeln, die Datei enthält die zuletzt gewählte
Anordnung. Ein manuell angepasster Split hat beim nächsten Start Vorrang
vor dem Standardwert.

- **Desktop** enthält Formatversion, Kennung der laufenden Systemsitzung,
  aktiven Monitor, sichtbare Workspaces je Monitor und die Liste der von
  HyprMac minimierten Fenster.
- **Workspace** enthält Monitor und Schreibtisch, das aktive Layout, das zuletzt
  fokussierte Fenster, den Dwindle-Baum, die Master-Reihenfolge samt Anteilen
  und die Rechtecke der frei platzierten Fenster.

Nur HyprMac schreibt diese Datei. Accessibility-Objekte und Zwischenbilder
von Animationen bleiben außen vor.

### Zuordnung zu Mission Control

Das optionale Feld `location` eines Workspaces enthält die Monitor- und
Schreibtisch-UUID sowie `selected`. Pro Kombination darf höchstens ein Workspace
ausgewählt sein. Ein Neustart von macOS behält die Zuordnung, das Layout
und den Master-Anteil. Numerische Space-IDs dienen nur dem aktuellen
Abgleich mit dem WindowServer.

Der ausgewählte Workspace speichert unter `lastWorkspace` optional den Namen
seines Vorgängers. Diese Angabe übersteht einen App- und einen Systemneustart.
Fehlt sie, beginnt die Navigation ohne Verlauf.
Zeigt der Name inzwischen auf einen anderen Monitor oder Schreibtisch, bleibt
er bei **Zuletzt** unberücksichtigt.

Die [Monitorregeln](Workspaces.md#monitorregeln) stammen beim Start aus
Lua. Der gespeicherte Zustand enthält die zuletzt angewandte Zuordnung und
die manuell gewählten Layouts. Temporäre Regeln aus CLI oder MCP ändern die
Konfigurationsdatei nicht. Die Liste der Regeln wird nicht mitgespeichert.

Bei minimierten Fenstern kann der logische Umzug vor dem tatsächlichen
Monitorwechsel stattfinden. Das optionale Feld `relocationSources` ordnet
solchen Fenster-IDs den vorherigen Schreibtisch zu. Solange macOS noch den
alten Schreibtisch meldet, bleibt der neue Layoutplatz erhalten. Ist der
Quellschreibtisch inzwischen inaktiv, wartet das Fenster dort, bis ein
Umzug möglich ist. Die Bestätigung am Ziel oder die Zuordnung zu einem
anderen Schreibtisch beendet diesen Übergang. Nach einem Neustart von
macOS verfallen diese Einträge zusammen mit den Fenster-IDs.

Liefert Accessibility für einen anderen Schreibtisch keine Fenster, prüft
HyprMac die gespeicherte Prozess-ID und Startzeit. Meldet der WindowServer
die bekannte Fensternummer auf einem inaktiven Schreibtisch, bleibt sie
dort im Layout erhalten. Erst wenn Accessibility das Fenster liefert,
kann HyprMac es wieder bewegen.

### Wann schreiben?

HyprMac speichert nach logischen Änderungen, nach einer manuellen
Größenänderung und beim regulären Beenden. Rasch aufeinanderfolgende
Änderungen fasst es zusammen und ersetzt die Datei atomar. Ein Absturz kann
die jüngsten noch ungesicherten Änderungen kosten.

## Reihenfolge beim Start

1. HyprMac lädt Konfiguration und gespeicherten Zustand und prüft Formatversion
   und Referenzen. Eine unlesbare Datei oder eine unbekannte Version bleibt
   unter anderem Namen für die Diagnose erhalten. Der Desktop entsteht dann aus
   der aktuellen Umgebung.
2. Es erfasst Monitore, laufende Fenster und erreichbare Anwendungen. Vor
   diesem Abgleich bewegt es keine Fenster.
3. Es prüft die Systemsitzung. Bei einer neuen oder unklaren Sitzung übernimmt
   es nur Zuordnung, Layout und Anteil des Hauptfensters.
4. Es entfernt veraltete Verweise und ordnet neue Fenster über Regeln zu. Ein
   verschwundenes Fenster öffnet es nie anhand der gespeicherten ID.
5. Es berechnet die Ziele aus den aktuellen Arbeitsflächen und wendet sie über
   den normalen [Zustandsabgleich](Synchronization.md) an.

## Interaktives Resize

Dwindle speichert Änderungen an den betroffenen Teilungsverhältnissen.
Master erhält neben `masterRatio` optional `stackWeights` pro Fenster.
Die Gewichte beschreiben relative Höhen und müssen positiv und höchstens
eins sein. Fehlende Gewichte übernehmen den Durchschnitt der sichtbaren
Zeilen. Der Zustand wird erst beim Loslassen übernommen. Beim Wechsel der Boot-Sitzung
verfallen die Gewichte zusammen mit den Fenster-IDs.

## Anmeldestart

`tiling` speichert die letzte explizite Entscheidung über Aktivieren oder
Pausieren. Fehlt das Feld, startet HyprMac pausiert.
Automatisches Wiederherstellen der Fenster beim Beenden ändert die Einstellung
nicht. Die Anmeldung selbst verwaltet macOS als Anmeldeobjekt der App.

## Wiederaufnahme nach einem Absturz

Solange Tiling aktiv ist, beobachtet ein Kindprozess über `kqueue` und
`EVFILT_PROC` ausschließlich den eigenen Elternprozess. Bei einem
Absturzsignal startet er AppKit, übernimmt den privaten IPC-Endpunkt,
liest die letzte atomare Sicherung und gleicht sie mit dem Fensterbestand
ab. Der Prozess übernimmt keine alten AX-Referenzen. Er beobachtet erst
nach einer Minute wieder Abstürze. Beim Pausieren und vor dem regulären
Beenden endet der Kindprozess. Bei SIGTERM und SIGKILL bleibt HyprMac aus.

## Monitorwechsel

Während des Ruhezustands pausieren Fensterbewegungen und Bildschirmvorschauen.
Nach dem Aufwachen wartet HyprMac fünf Sekunden auf das Dock. Ein Wechsel der
Monitore oder der aktiven Schreibtische braucht zwei vollständige, identische
Messungen im Abstand von mindestens 250 ms. Die Inventur übernimmt nur eindeutige
Display-UUIDs mit gültigen Arbeitsflächen und passenden Mission-Control-Daten.
Bis dahin bleibt die letzte Zuordnung erhalten. Die CLI meldet
`updatingDisplays: true`, Layoutbefehle warten auf eine erneute Eingabe.
Veraltete AX-Messungen und laufende Animationen werden verworfen. Bei fehlenden
Daten prüft die App selbstständig erneut, auch ohne weitere Systemmeldung.

Verschiebt macOS einen Schreibtisch beim Ab- oder Andocken, folgen seine
HyprMac-Workspaces der eindeutigen Schreibtisch-UUID. Die Auswahl, die
Reihenfolge und die Layouts bleiben dabei auch über einen Neustart erhalten.
Taucht die UUID auf dem alten Monitor wieder auf, folgt die Gruppe zurück.
Bei gemeinsam genutzten Schreibtischen bleiben die Zuordnungen je Monitor
getrennt. Für entfernte Monitore ohne entsprechende UUID bleibt die Gruppe
gespeichert. Weist macOS einzelne Fenster einem anderen Schreibtisch zu,
hat ihre aktuelle Zuordnung Vorrang. HyprMac verschiebt keine nativen Spaces.

## Browser-Sitzung

Der [Sitzungskern](../Sources/HyprBrowserKit/BrowserStore.swift) verwendet
`~/.hyprbrowser/session.sqlite3`. SQLite speichert drei Arten von JSON-Datensätzen
in `records`. Der Index enthält die Profile und Fensterreihenfolge. Pro Fenster
gibt es Name, Öffnungszustand, aktives Profil und die geordneten Tab-IDs samt
Auswahl je Profil. Jede Tab-ID verweist auf einen eigenen Datensatz mit
Adresse, Titel und gegebenenfalls einem Pin. Eine Titeländerung schreibt nur
diesen Datensatz neu.

HyprBrowser legt neue Sitzungen mit `PRAGMA user_version = 1` an und öffnet
auch Sitzungen früherer Builds mit Version 2 oder 3. Unbekannte Versionen
lehnt er ab, ohne die Datei zu ändern.

Ein T3-Datensatz enthält die Thread-ID, die Umgebungs-ID und gegebenenfalls
die Kennzeichnung als eigene Fensteransicht. Bei lokalen IDs ohne Umgebung
bindet die gespeicherte MCP-Adresse die Referenz an den Server. Anmeldedaten,
Nachrichten, Entwürfe, Projektnamen und Threadtitel bleiben außerhalb von
SQLite. Der T3-Pin behält die Referenz beim Entladen.

Ein Web-Pin enthält Geltungsbereich, Herkunftsprofil, Startadresse, Entladezustand
und optional Name und Icon. Ein fensterweiter Pin steht nur in der Tab-Liste
seines Herkunftsprofils. Wählt ein anderes Profil diesen Pin aus, speichert
es die ID in `sharedSelection` und behält seine lokale `selection`.
Entladen setzt die Adresse auf die Startadresse zurück, löscht den
Seitentitel und entfernt Verweise auf den Pin aus der aktuellen Auswahl
aller Profile des Fensters. Der WebKit-Speicher bleibt erhalten.

Jede Änderung arbeitet auf einer Kopie des Modells. Erst nach erfolgreichem
Commit wird sie sichtbar. Beim Start prüft HyprBrowser Schema, IDs, Referenzen,
Auswahl und Adressen. Dabei muss die Herkunft jedes Pins zu seiner
Tab-Sammlung passen. Eine profilübergreifende Auswahl darf nur auf einen
fensterweiten, nicht entladenen Pin desselben Fensters zeigen.
Ein unbekanntes Schema oder eine inkonsistente Sitzung
bricht den Start ab. Die App legt darüber keine leere Sitzung an.

Benannte Fenster behalten beim Schließen ihre Tabs und Pins. Schließt das
Fenster mit dem letzten sichtbaren normalen Tab, erfolgen beide Änderungen
in derselben Transaktion. Ein unbenanntes Fenster verliert beim Schließen seine
Sammlungen. Bei Pins oder Tabs in anderen Profilen wartet der Browser vor dem Schreiben
auf die [Bestätigung](Control.md#schließen-mit-bestätigung). Die Trennung
von Website-Daten und Tab-Metadaten beschreibt die [Browserarchitektur](HyprBrowser.md).
Adressen können vertrauliche Pfade und Query-Parameter enthalten. Die
Datenbank liegt im privaten App-Verzeichnis und ist selbst nicht verschlüsselt.
