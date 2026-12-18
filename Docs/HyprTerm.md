# HyprTerm

[Systemaufbau](Architecture.md) · [Persistenz](Persistence.md) · [Command API](Control.md)

HyprTerm ist als minimalistisches Terminal für Apple Silicon ab macOS 26
mit aktivem SIP geplant. Die App soll eigenständig laufen. Optional ordnet
HyprMac ihre Fenster auf dem Desktop an. Bisher gibt es zwei isolierte
Versuche. Die App und ihre Befehle sind noch nicht verfügbar.

## Was die Versuche zeigen

In jedem Versuch lief der Kindprozess nach dem abrupten Abbruch des
Clients weiter. Ein neuer Client sah auch die während der Trennung geschriebene
Ausgabe im Alternate Screen. Beide Versuche prüften Größenwechsel und die
Rückkehr zum normalen Bildschirm.

- Der [eigene PTY-Server mit libghostty-vt](../Experiments/HyprTerm/GhosttyVT/README.md)
  übergab einen binären Snapshot an eine zweite Instanz derselben
  Bibliotheksversion. Auch ein geteiltes UTF-8-Zeichen und eine begonnene
  Steuersequenz ließen sich nach der Übergabe vervollständigen. 100 nummerierte
  Zeilen kamen in Reihenfolge an. Das Kind erhielt auf eine Cursorabfrage
  genau eine Antwort.
- Beim [privaten tmux-Server](../Experiments/HyprTerm/Tmux/README.md)
  las ein neuer tmux-Client das aktualisierte Bild über eine zusätzliche PTY.
  Ob jeder Zwischenstand ankam, blieb offen.

Beide Versuche nutzten synthetische Ausgabe ohne Fenster. Beim Wiederverbinden
maß der VT-Versuch im laufenden Prozess bis zum geprüften Text und beim Start
eines neuen CLI-Clients bis zur Textmarke über eine Pipe. Bei tmux endete die
Messung an der Client-PTY. Die unterschiedlichen Messwege und die wechselnde
Systemlast erlauben keine Rangfolge. Keiner der Versuche maß die Zeit bis zum
sichtbaren Bild.

## Voraussetzungen für die Übernahme mit Metal

Vorrang hat ein eigener Sitzungsdienst mit Pseudoterminal (PTY) und
libghostty-vt. tmux bleibt die Rückfalloption, bis ein neuer Client
die laufende Sitzung nachweislich mit Ghosttys eigenem Metal-Renderer übernimmt.
Ghosttys [Einbettungsschnittstelle](Animations.md#grenzen-und-alternativen)
ist intern. Der Versuch muss deshalb die genaue Ghostty-Version festhalten.

Das erste Bild muss den aktiven Bildschirm samt Cursor korrekt zeigen.
Terminalmodi und Größenwechsel müssen weiter funktionieren. Bei laufender
Ausgabe muss der Übergang Reihenfolge und Anzahl der Bytes erhalten. Im Test
muss das Kind jede Eingabe und jede Terminalantwort genau einmal erhalten.
Zu messen sind die Zeiten bis zum ersten Bild und von der Eingabe bis zur
sichtbaren Reaktion. Ein ausgelesenes GPU-Bild belegt den Bildinhalt.
Wann der Monitor das Bild zeigt, lässt sich daraus allein nicht ableiten.

## Trennen und wiederverbinden

Im Zielbild hat jede **Sitzung** eine stabile ID. Der Dienst hält die
Shell samt laufenden Programmen, die PTY, den normalen und den alternativen
Bildschirm, den Verlauf und den Parserzustand. Ein Client ist hier die
Oberfläche, die diesen Zustand abruft und darstellt.

1. Beim Trennen verliert der Client das Eingaberecht. Der Dienst liest die
   PTY weiter. Nur er beantwortet Terminalabfragen, auch bei verbundenem Client.
2. Beim Verbinden ordnet der Dienst Ausgabe, Größenänderungen und die
   Snapshot-Erstellung in eine gemeinsame Reihenfolge. Der Snapshot enthält
   den Zustand bis zu diesem Punkt. Spätere Änderungen warten im Puffer.
3. Der neue Client lädt den Snapshot und verarbeitet danach die gepufferten
   und laufenden Änderungen in Reihenfolge. Nur der aktive Client darf Eingaben
   senden. Nach einem Abbruch wiederholt er unbestätigte Eingaben nie automatisch.

Sitzungen sind standardmäßig **persistent**. Wenn du einen Tab, ein Fenster
oder die App schließt, trennst du nur die Ansicht. Der Dienst und die
Sitzung laufen weiter, bis du die Sitzung beendest oder die Shell endet.
Eine kurzlebige Sitzung (**ephemeral**) endet auch, wenn du ihre letzte
Ansicht schließt. Vorschauen zählen dabei nicht als Ansichten.

Sind neben der Shell noch Programme aktiv, soll HyprTerm sie vor dem
Beenden auflisten und nachfragen. Das gilt auch beim Zurücksetzen eines
Environments, sofern dabei Prozesse enden würden. Ohne Bestätigung läuft
die Sitzung weiter. Wie der Dienst bei einem unerwarteten Clientverlust
mit kurzlebigen Sitzungen umgeht, ist noch offen.

HyprTerm speichert Sitzungsmetadaten und Fensterlayouts getrennt vom
laufenden Terminalzustand. Beim Start gleicht die App gespeicherte IDs mit
dem Dienst ab. Ein Snapshot überträgt den Terminalzustand an eine neue
Ansicht. Er kann keinen beendeten Prozess wiederherstellen. Nach einem
Dienstabsturz ist die Fortsetzung einer Sitzung ungewiss. Ein Neustart von
macOS beendet die lokalen Prozesse.

Der VT-Versuch hat nur einen aktiven Client. Offen sind parallele Leser,
die Zuständigkeit für Größenänderungen und die Puffergrenze für langsame
Clients. Zu klären bleibt, wie der Dienst startet und nach der letzten
Sitzung endet. Auch die Übergabe zwischen unterschiedlichen Snapshot-Versionen
ist offen, etwa wenn nach einem App-Update ein älterer Dienst weiterläuft.

## Fenster und SessionView

In der geplanten Oberfläche zeigt ein **Pane** eine Sitzung. Ein Tab ordnet seine
Panes in Splits an, ein Fenster enthält Tabs. Eine Sitzung lässt sich aus
einem Split in ein eigenes Fenster lösen und wieder einfügen. Ihre ID und
Prozesse bleiben gleich.

Die **SessionView** lässt sich als Overlay oder eigenes Fenster öffnen.
Beide Ansichten teilen sich Sitzungsliste, Suchtext und Auswahl. Die Liste
gruppiert Sitzungen nach Projekt und Worktree. Für jeden Worktree zeigt
sie Branch, lokale Änderungen und laufende Agents an.

Hier kannst du Sitzungen anlegen, benennen, anheften, verbinden, trennen
und beenden. Die Suche nutzt Metadaten wie Name, Projekt, Arbeitsverzeichnis
und Worktree. Die Vorschau zeigt die aktuelle Ausgabe. Aktivität und
ungelesene Ausgabe bleiben auch bei ausgeblendeter Vorschau erkennbar.

## Lua-Environments und Worktrees

Geplant sind wiederverwendbare Lua-Vorlagen für benannte Sitzungen,
Arbeitsverzeichnisse, Startbefehle, Umgebungsvariablen, Fenster, Tabs und
Splits. Jeder Worktree erhält ein eigenes Environment aus seiner Vorlage.

Zum Beispiel öffnet die Vorlage `dev` in den Worktrees `login` und `sync`
je eine Shell neben einem Testlauf. Verbreiterst du die Shell in `login`,
bleibt `sync` unverändert. Erneutes Öffnen von `login` stellt den geänderten
Split wieder her. HyprTerm startet nur fehlende Sitzungen und führt in
laufenden Sitzungen keine Startbefehle erneut aus. Das Layout aus der Vorlage
lässt sich ausdrücklich wiederherstellen.

HyprTerm soll Repositories und Worktrees automatisch erkennen, auch solche
aus T3 Code. Du kannst einen Worktree für einen neuen oder bestehenden
Branch anlegen. Mit einer passenden Vorlage erstellt HyprTerm das
Environment automatisch. Beim Wechsel bleiben die anderen Sitzungen aktiv.

Vor dem Entfernen prüft HyprTerm den Pfad, aktive Sitzungen, lokale
Änderungen, unversionierte und ignorierte Dateien sowie Commits, die
nur über diesen Worktree erreichbar sind. Bei unklarem Zustand bricht
die App ab. Droht Datenverlust, fragt sie nach Bestätigung. Für eine
automatische Bereinigung kommen nur Worktrees infrage, die HyprTerm
nachweislich selbst angelegt hat. Wann sie stattfinden darf, bleibt offen.

## Coding-Agents

Geplant sind getrennte Adapter, etwa für Codex und Claude Code. Über Hooks
und Ereignisse ordnet HyprTerm den Status eines erkannten Agents der Sitzung,
dem Worktree und dem Repository zu. Ohne diese Signale bleibt der Status
unbekannt. Die SessionView zeigt ausstehende Freigaben an. Du antwortest im
Terminal. Bei Abschluss einer Aufgabe kann HyprTerm dich benachrichtigen.

T3 Code bleibt unverändert. Eine eigene Aufgabenverwaltung und die gemeinsame
Projektsteuerung über mehrere Apps sind spätere Optionen.

## Steuerung und Schutz

Alle Benutzeraktionen sollen über HyprTerms eigenen IPC-Server und die
[gemeinsame Command API](Control.md#unabhängige-ipc-server) für CLI und MCP
erreichbar sein. Der interne Datenstrom zwischen Dienst und Ansicht bleibt
davon getrennt. Offen sind das Protokoll, die Zuständigkeit für den
IPC-Server und die Befehle, die bei geschlossener Oberfläche verfügbar
sein sollen.

Terminaleingaben können Befehle ausführen. Vorschauen und Ausgaben können
Geheimnisse enthalten. Für Eingaben und das Lesen von Inhalten braucht ein
Client getrennte, serverseitig geprüfte Freigaben. Die Benutzer-ID allein
[unterscheidet keine Programme](Control.md#transport-und-ergebnisse).
Status, Suche und Protokolle enthalten weder Terminalinhalte noch Werte von
Umgebungsvariablen. HyprTerm speichert keine Vorschauen. Auch über CLI und
MCP gelten dieselben Rückfragen bei drohendem Datenverlust.

Die eigene Lua-Datei unterstützt im Zielbild Live Reload. Globale Kürzel
entstehen ausschließlich durch explizites `bind(...)`. Ohne Bindings bleiben
alle Tasten frei. Ab dem ersten UI-Target sind Deutsch, Englisch, Französisch,
Spanisch und Italienisch vorgesehen. Es gilt die macOS-Sprache der App mit
englischem Rückfall, optional überschrieben durch Lua. Maschinenformate
bleiben sprachunabhängig.
