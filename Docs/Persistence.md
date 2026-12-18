# Persistenz und Wiederherstellung

[Übersicht](../README.md) · [Workspaces](Workspaces.md) · [Synchronisation](Synchronization.md)

Persistenz gehört zur ersten Version. HyprMac speichert die Organisation des
Desktops. [HyprBrowser](HyprBrowser.md#speicherung-und-grenzen) verwaltet
seine Sitzungen selbst. Dasselbe ist für [HyprTerm](HyprTerm.md#trennen-und-wiederverbinden)
geplant. Ein Neustart des Window Managers darf laufende Shells und
Browserfenster nicht beenden.

## Zwei Neustartfälle

| Zustand | Nur HyprMac startet neu | macOS startet neu |
| --- | --- | --- |
| Workspaces | Vorhandene Workspaces mit laufenden Fenstern abgleichen | Workspace-Definitionen und dauerhafte Workspaces wiederherstellen |
| Monitore | Bevorzugte Zuordnung und sichtbare Workspaces übernehmen, soweit möglich | Zuordnung mit den angeschlossenen Displays abgleichen |
| Layouts | Aktives Layout und alle bereits verwendeten Layoutzustände pro Workspace laden | Aktives Layout und Präferenzen behalten, Fensterbezüge neu aufbauen |
| Fenster | Offene Fenster zuordnen, Floating-Geometrien auf Sichtbarkeit prüfen | Fenster neu erkennen und Regeln anwenden |
| Fokus | Zuletzt fokussiertes Fenster als Hinweis verwenden | Aktuellen Systemfokus berücksichtigen |
| Laufende Aktionen | Animationen, Mausinteraktionen und offene Aufträge verwerfen | Ebenfalls verwerfen |

Eine exakte Wiederherstellung fremder Fenster über einen Systemneustart hinweg
ist kein Versprechen der ersten Version. Ein Titel wie „README.md“ identifiziert
kein Fenster eindeutig. Ein Workspace mit einer Vorlage lässt sich gezielt
öffnen. Die Wiederherstellung führt keine Startbefehle der Vorlage aus.

## Vorschlag für den gespeicherten Zustand

HyprMac schreibt eine versionierte JSON-Datei mit Swift `Codable`. Der
Speicherzustand ist eine eigene Datenstruktur. Die Lua-Konfiguration beschreibt
Vorgaben und Regeln, der gespeicherte Zustand enthält die zuletzt gewählte
Anordnung. Ein manuell angepasster Split hat beim nächsten Start Vorrang
vor dem Standardwert.

- **Desktop** enthält Formatversion, Kennung der laufenden Systemsitzung und
  die Zuordnung sichtbarer Workspaces zu Monitoren.
- **Workspace** enthält ID, Namen, Art, Persistenz bei Leerstand, bevorzugten
  Monitor, aktives Layout, zuletzt fokussierte Fenster-ID und Fensterbestand.
- **Layout** enthält nur den Zustand der bereits verwendeten Layouts, etwa den
  Dwindle-Baum oder die Master-Reihenfolge samt Verhältnissen.
- **Fenster** enthält einen Verweis auf die laufende Fensterinstanz, den
  Floating-Status und gegebenenfalls das zuletzt manuell gesetzte Rechteck.

Nur HyprMac schreibt diese Datei. Accessibility-Objekte, Socket-Verbindungen,
Terminalausgaben, Webseiten und Animationsframes bleiben außen vor.

### Zuordnung zu Mission Control

Das optionale Feld `location` eines Workspaces enthält die Monitor- und
Schreibtisch-UUID sowie `selected`. Pro Kombination darf höchstens ein Workspace
ausgewählt sein. Ein Neustart von macOS behält die Zuordnung, das Layout
und den Master-Anteil. Numerische Space-IDs dienen nur dem aktuellen
Abgleich mit dem WindowServer.

Der ausgewählte Workspace speichert unter `lastWorkspace` optional den Namen
seines Vorgängers. Diese Angabe übersteht einen App- und einen Systemneustart.
Fehlt sie in einer älteren Datei, beginnt die Navigation ohne Verlauf.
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

Zustände aus Version 1 ohne `location` bleiben lesbar. Die bisher sichtbaren
Workspaces werden den aktiven Schreibtischen zugeordnet. HyprMac sortiert
bekannte Fenster anhand der tatsächlichen Space-Zugehörigkeit ein. Ein
bisher versteckter Workspace wird anhand seiner Fenster zugeordnet und
bleibt zunächst im Hintergrund.

Liefert Accessibility für einen anderen Schreibtisch keine Fenster, prüft
HyprMac die gespeicherte Prozess-ID und Startzeit. Meldet der WindowServer
die bekannte Fensternummer auf einem inaktiven Schreibtisch, bleibt sie
dort im Layout erhalten. Erst wenn Accessibility das Fenster liefert,
kann HyprMac es wieder bewegen.

### Wann schreiben?

Nach logischen Änderungen einen konsistenten Stand zum Schreiben übergeben.
Rasch aufeinanderfolgende Änderungen zusammenfassen und die Datei außerhalb
der Zustandsverwaltung seriell und atomar ersetzen. Nach einer manuellen
Größenänderung und beim regulären Beenden den letzten Stand sichern. Ein Absturz kann
die jüngsten noch ungesicherten Änderungen kosten.

## Reihenfolge beim Start

1. Konfiguration und gespeicherten Zustand laden. Formatversion und Referenzen
   prüfen. Eine unlesbare oder neuere unbekannte Version für die Diagnose
   erhalten und den Desktop aus der aktuellen Umgebung aufbauen.
2. Monitore, laufende Fenster und erreichbare Anwendungen erfassen. Vor diesem
   Abgleich keine Fenster verschieben oder leere Workspaces verwerfen.
3. Die Systemsitzung prüfen. Bei unklarer Identität nur die sicheren
   Präferenzen übernehmen. HyprTerm und HyprBrowser sollen über IPC stabile IDs
   ihrer offenen Fenster liefern. Fremde Fenster nur eindeutig innerhalb
   derselben Sitzung zuordnen. Mehrdeutige Kandidaten wie neue Fenster behandeln.
4. Veraltete Verweise entfernen, neue Fenster über Regeln zuordnen und das
   aktive Layout je Workspace abgleichen. Inaktive Layouts beim nächsten
   Aktivieren bereinigen. Ein verschwundenes Fenster nie allein aufgrund der
   gespeicherten ID neu öffnen.
5. Ziele aus den aktuellen Arbeitsflächen berechnen und über den normalen
   [Zustandsabgleich](Synchronization.md) anwenden. Erst danach den
   abgeglichenen Stand sichern.

## Interaktives Resize

Dwindle speichert Änderungen an den betroffenen Teilungsverhältnissen.
Master erhält neben `masterRatio` optional `stackWeights` pro Fenster.
Die Gewichte beschreiben relative Höhen und müssen positiv und höchstens
eins sein. Fehlende Gewichte übernehmen den Durchschnitt der sichtbaren
Zeilen. Frühere Dateien verwenden weiter gleich hohe Zeilen. Der Zustand
wird erst beim Loslassen übernommen. Beim Wechsel der Boot-Sitzung
verfallen die Gewichte zusammen mit den Fenster-IDs.

## Anmeldestart

`tiling` speichert die letzte explizite Entscheidung über Aktivieren oder
Pausieren. Ältere Dateien ohne dieses optionale Feld starten pausiert.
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

## Monitorwechsel und Verbindungsabbruch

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

Verlieren HyprTerm oder HyprBrowser die Verbindung zum Window Manager, müssen
sie von HyprMac ausgeblendete Fenster selbst wieder zugänglich machen können.
Vom Benutzer minimierte Fenster bleiben minimiert. Nach Wiederverbindung
melden die Apps ihren aktuellen Bestand. Für geparkte Fremdfenster brauchen
wir einen eigenen Wiederherstellungstest.

## Browser-Sitzung

Der [Sitzungskern](../Sources/HyprBrowserKit/BrowserStore.swift) verwendet
`~/.hyprbrowser/session.sqlite3`. SQLite speichert drei Arten von JSON-Datensätzen
in `records`. Der Index enthält die Profile und Fensterreihenfolge. Pro Fenster
gibt es Name, Öffnungszustand, aktives Profil und die geordneten Tab-IDs samt
Auswahl je Profil. Jede Tab-ID verweist auf einen eigenen Datensatz mit
Adresse, Titel und gegebenenfalls einem Pin. Eine Titeländerung schreibt nur
diesen Datensatz neu.

HyprBrowser liest bestehende Sitzungen in Schema 1. Erst beim **ersten
Anheften** setzt er `PRAGMA user_version` in derselben Transaktion wie den
Pin auf 2. Schlägt das Speichern fehl, bleibt auch die Schemaversion
unverändert. Nach dem Wechsel lehnen ältere Builds mit ausschließlicher
Unterstützung für Schema 1 die Sitzung ab. So kann beim Speichern mit
einem älteren Build kein Pin unbemerkt verloren gehen. Auch das Loslösen
aller Pins setzt die Version nicht zurück.

Der erste erfolgreich gespeicherte native Tab hebt Schema 1 oder 2
in derselben Transaktion auf **Schema 3** an. Frühere Leser lehnen es ab.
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

## Noch zu prüfen

- Wie erkennen wir dieselbe Systemsitzung und dieselbe fremde Fensterinstanz
  zuverlässig, auch wenn eine numerische ID erneut vergeben wurde?
- Wie erkennen wir zwei gleichartige Monitore nach einem Dock-Wechsel?
- Wie verhalten sich Kaltstart, verspätete IPC-Anmeldung, beschädigte Datei
  und ein Absturz während des Speicherns? Diese Fälle gehören in die Tests.
