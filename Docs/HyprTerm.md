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

Beide Versuche nutzten synthetische Ausgabe ohne Fenster. Beim Neuverbinden
maß der VT-Versuch bis zum dekodierten und geprüften Text, tmux bis zur
Textmarke an der Client-PTY. Systemlast und Cachezustand waren nicht
kontrolliert. Die Messwerte erlauben weder eine Rangfolge noch eine Aussage
zur Zeit bis zum sichtbaren Bild.

## Voraussetzungen für die Übernahme mit Metal

Vorrang hat ein eigener Sitzungsdienst mit Pseudoterminal (PTY) und
libghostty-vt. tmux bleibt die Rückfalloption, bis ein neuer Client
die laufende Sitzung nachweislich mit Ghosttys eigenem Metal-Renderer übernimmt.
Dafür muss das erste Bild den aktiven Bildschirm und Cursor korrekt zeigen.
Terminalmodi und Größenwechsel müssen weiter funktionieren. Bei laufender
Ausgabe muss der Übergang Reihenfolge und Anzahl der Bytes erhalten. Im Test
muss das Kind jede Eingabe und jede Terminalantwort genau einmal erhalten.
Zu messen sind die Zeiten bis zum ersten Bild und von der Eingabe bis zur
sichtbaren Reaktion.

## Trennen und wiederverbinden

Im Zielbild hat jede **Sitzung** eine stabile ID. Der Dienst hält die
Shell samt laufenden Programmen, die PTY, den normalen und den alternativen
Bildschirm, den Verlauf und den Parserzustand.

1. Beim Trennen verliert der Client das Eingaberecht. Der Dienst liest die
   PTY weiter. Nur er beantwortet Terminalabfragen, auch bei verbundenem Client.
2. Beim Verbinden ordnet der Dienst Ausgabe, Größenänderungen und die
   Snapshot-Erstellung in eine gemeinsame Reihenfolge. Der Snapshot enthält
   den Zustand bis zu diesem Punkt. Spätere Änderungen warten im Puffer.
3. Der neue Client lädt den Snapshot und verarbeitet danach die gepufferten
   und laufenden Änderungen in Reihenfolge. Nur der aktive Client darf Eingaben
   senden. Nach einem Abbruch wiederholt er unbestätigte Eingaben nie automatisch.

Standardmäßig bleibt die Sitzung **persistent**. Das Schließen eines Tabs,
eines Fensters oder der App trennt nur die Ansicht. Du kannst die Sitzung
gezielt beenden. Bei einer kurzlebigen Sitzung (**ephemeral**) beendet
auch das Schließen der letzten Ansicht die Sitzung. Laufen noch Prozesse,
zeigt HyprTerm vor dem Beenden die betroffenen Prozesse an und fragt nach
Bestätigung. Bei Abbruch bleibt die Sitzung offen.

HyprTerm speichert Sitzungsmetadaten und Fensterlayouts getrennt vom
laufenden Terminalzustand. Beim Start gleicht die App gespeicherte IDs mit
dem Dienst ab. Der Snapshot dient der Übergabe. Nach einem Dienstabsturz
oder macOS-Neustart ist die Fortsetzung laufender Prozesse nicht zugesichert.

## Fenster und SessionView

Ein **Pane** zeigt eine Sitzung. Ein Tab ordnet seine Panes in Splits an,
ein Fenster enthält Tabs. Eine Sitzung lässt sich aus einem Split in ein
eigenes Fenster lösen und wieder einfügen. Ihre ID und Prozesse bleiben gleich.

Die **SessionView** lässt sich als Overlay oder eigenes Fenster öffnen.
Sitzungsliste, Suchtext und Auswahl bleiben beim Wechsel erhalten. Hier kannst
du Sitzungen benennen, anheften, verbinden, trennen und beenden. Die Suche
nutzt Metadaten wie Name, Projekt, Arbeitsverzeichnis und Git-Worktree.
Eine Vorschau zeigt die aktuelle Ausgabe. Aktivität und ungelesene Ausgabe
bleiben auch bei ausgeblendeter Vorschau erkennbar.

## Lua-Environments und Worktrees

Ein Environment ist eine wiederverwendbare Lua-Vorlage für Arbeitsverzeichnis,
Startbefehle, Umgebungsvariablen und anfängliches Layout. Jeder Worktree
erhält eine eigene Instanz der Vorlage.

Zum Beispiel öffnet die Vorlage `dev` in den Worktrees `login` und `sync`
je eine Shell neben einem Testlauf. Verbreiterst du die Shell in `login`,
bleibt `sync` unverändert. Erneutes Öffnen von `login` aktiviert die vorhandene
Instanz samt geändertem Split. Die Startbefehle laufen kein zweites Mal.
Nur explizites Zurücksetzen wendet die Vorlage erneut an.

HyprTerm erkennt Git-Worktrees, auch solche aus T3 Code. Du kannst neue
anlegen und zwischen ihnen wechseln. Vor dem Entfernen prüft HyprTerm den
Pfad, lokale Änderungen, unversionierte Dateien und laufende Sitzungen.
Bei unklarem Zustand bricht die App ab. Droht Datenverlust, fragt sie nach
Bestätigung. Fremde Worktrees entfernt sie nie automatisch.

Optionale Hooks und Ereignisse von Coding-Agents können Status, ausstehende
Freigaben und Abschluss melden. Ohne solche Signale bleibt der Status unbekannt.
T3 Code bleibt unverändert. Eine eigene Aufgabenverwaltung und die gemeinsame
Projektsteuerung über mehrere Apps sind spätere Optionen.

## Steuerung und Schutz

Alle Benutzeraktionen sollen über HyprTerms eigenen IPC-Server und die
[gemeinsame Command API](Control.md#unabhängige-ipc-server) für CLI und MCP
erreichbar sein. Der interne Datenstrom zwischen Dienst und Ansicht bleibt
davon getrennt. Das genaue Protokoll und die Rechtevergabe sind offen.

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
