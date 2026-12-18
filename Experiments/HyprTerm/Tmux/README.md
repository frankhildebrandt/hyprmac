# HyprTerm mit tmux im Headless-Test

Ein privater tmux-Server hielt in drei Läufen denselben Kindprozess samt
Terminalzustand über den abrupten Verlust des Clients hinweg am Leben.
Auch im Alternate Screen kam die während der Trennung geschriebene Änderung
beim neuen Client an. Damit ist der Prozesswechsel auf Clientseite für
diesen synthetischen Fall machbar. Eine Integration in HyprTerm steht aus.

## Reproduzieren

Auf Apple Silicon mit macOS 26+, Xcode mit Swift 6.2+ und `pkg-config`.
Im Repository beginnen. Das Skript lädt die offiziellen Release-Archive
für tmux 3.8a und libevent 2.1.13, prüft beide SHA-256-Werte und baut
in einem neuen Verzeichnis unter `/private/tmp`. Die Prüfsummen stammen
aus den Homebrew-Formeln für [tmux](https://github.com/Homebrew/homebrew-core/blob/HEAD/Formula/t/tmux.rb)
und [libevent](https://github.com/Homebrew/homebrew-core/blob/HEAD/Formula/lib/libevent.rb).
Nur libevent erhält einen lokalen Installationspräfix im Build-Verzeichnis.
tmux verwendet die statische libevent und das ncurses von macOS.

```sh
cd Experiments/HyprTerm/Tmux
sh build-tmux.sh
# Die ausgegebene export-Zeile mit dem absoluten Pfad in dieser Shell ausführen.
"$TMUX_BIN" -V
swift build
swift test
xcrun swift-format lint --strict -r Package.swift Sources Tests
swift build -c release
for i in 1 2 3; do .build/release/TmuxProbe || break; done
```

Der Quellbau bleibt für Wiederholungen im ausgegebenen temporären Verzeichnis.
Bei SDK 27.3 erkannte configure `pipe2`, das auf dem Testsystem 26.6.2 fehlt.
Der erste Serverstart endete in `evutil_make_internal_pipe_` mit SIGSEGV.
`ac_cv_func_pipe2=no` beim libevent-Bau behebt das. Der Versuchsaufbau
verzichtet auf zusätzliche Bibliotheken für Unicode und Speicherverwaltung
(`--disable-utf8proc --disable-jemalloc`). Die Unicode-Probe deckt Ω und 界 ab.
Komplexe Grapheme und Emoji-Breiten bleiben offen.

## Versuchsaufbau

Pro Lauf erzeugt das Swift-Paket ein eigenes Verzeichnis (0700), HOME
und einen Socket darin. Alle tmux-Aufrufe verwenden `-S` und `-f /dev/null`.
Der Server läuft mit `-D` als direkter Kindprozess. Alle weiteren Aufrufe
verwenden `-N`. Die einzige Sitzung enthält ein Pane ohne Statusleiste.
tmux führt das mitgebaute Swift-Programm `Fixture --raw` direkt aus.
Es gibt keine interaktive Shell, Benutzerkonfiguration, Agenten oder GUI.
Ein echter `tmux attach-session` liest und schreibt über eine eigene PTY
(`TERM=xterm-256color`). Das Kind hat eine zweite PTY im Raw-Modus ohne Echo.

1. Das Kind liest 120×40 Zellen per `TIOCGWINSZ` und wechselt von
   `READY-120x40` in den Alternate Screen. Dort schreibt es `BEFORE` und
   einen Zähler im Abstand von etwa 10 ms.
2. Der Treiber schickt ausschließlich seinem Client SIGKILL, prüft dessen
   Signalstatus und wartet auf eine leere Clientliste. Erst jetzt gibt
   eine Datei im privaten Verzeichnis den Wechsel auf `OFFLINE-Ω界-<PID>!`
   und `LIVE-<Zähler>` frei. `capture-pane` bestätigt das geänderte Bild
   ohne Client. Der erste neue Client liest den Unicode-Text bei laufender
   Ausgabe. Ob jeder Zwischenstand übertragen wird, prüft der Versuch nicht.
3. Das Kind stoppt den Zähler, leert die Anzeige, schreibt
   `AFTER-Ω界-<PID>!` und setzt den Cursor in Zeile 7, Spalte 13.
   Die 20 gemessenen Wiederverbindungen lesen jeweils diese einzige
   Textzeile aus der neuen Client-PTY. Das im Marker stehende `getpid()`
   stimmt mit `pane_pid` vor und nach den Abbrüchen überein. tmux meldet
   danach `alternate_on=1`, `cursor_x=12`, `cursor_y=6` (nullbasiert).
4. Der Treiber setzt die Client-PTY auf 80×24 und benachrichtigt seinen
   Client explizit per SIGWINCH. Auf ein einzelnes `k` und die getrennte
   Abfrage `?` meldet das Kind `80x24-count=1!`. Beim Verlassen des
   Alternate Screen erscheint das ursprüngliche Normalbild. Anschließend
   geht die Größe zurück auf 120×40.
5. Nach den Messungen liefert `remain-on-exit` den erwarteten Kindstatus 17.
   Der Treiber beendet Client und Server, wartet auf deren Ende und prüft
   die Entfernung des privaten Verzeichnisses. Bei Swift-Fehlern räumen
   die Objekte beim Freigeben auf. Ein harter Abbruch des Treibers selbst
   kann private Prozesse und Dateien zurücklassen.

## Messungen vom 18. Dezember 2026

Apple M5 Pro, arm64, macOS 26.6.2 (25G83), SIP aktiv, Apple Swift 6.4.4,
Release-Build. Drei aufeinanderfolgende Läufe mit jeweils frischem Server.
Zeiten in ms, RSS in KiB. Lauf 3 ist der abschließende Lauf.

| Lauf | Kind-PID | Echo p50 | Echo p95 | Attach p50 | Attach p95 | 800.000 Byte | RSS Server | RSS Kind |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 50564 | 0,040375 | 0,060833 | 5,400625 | 11,484417 | 204,428208 | 5184 | 11776 |
| 2 | 50760 | 0,039458 | 0,074708 | 4,013833 | 5,298083 | 206,849417 | 5504 | 11760 |
| 3 | 51162 | 0,026292 | 0,050834 | 5,013583 | 5,939292 | 206,695792 | 5552 | 11840 |

Die monotone Swift-Uhr `ContinuousClock` erfasst jede Dauer einzeln.
Nearest Rank wählt im sortierten Lauf den Rang ⌈n × p / 100⌉.
Bei 20 Attach-Versuchen ist p95 der zweithöchste Wert. Er schwankte
zwischen 5,298083 und 11,484417 ms. Systemlast und Caches waren unkontrolliert.

- **Attach** beginnt vor `openpty` und dem Start eines frischen
  tmux-Clientprozesses. Es endet, sobald der Treiber den vollständigen
  aktuellen Marker am PTY-Master gelesen hat. Prüfung der Trennung,
  Serverstart, laufender Übergang und Abfrage des Cursorzustands liegen
  außerhalb. Die Messung schließt die Ausgabe an einen lesbaren Client
  ein. Ein nachgeschalteter VT-Parser, Fensteraufbau und Metal-Frame fehlen.
- **RSS** stammt aus `proc_pidinfo(PROC_PIDTASKINFO)` bei ruhendem
  Normalbild ohne Client vor Echo und Durchsatz. Der Treiber zählt separat
  von Server und Kind und ist in der Tabelle ausgenommen. Das Kind hält
  bereits die vorbereiteten 800.000 Byte. Gemeinsame Speicherseiten können
  in beiden RSS-Werten stecken.
- **Echo** beginnt unmittelbar vor dem Schreiben eines ASCII-`e` am
  PTY-Master und endet beim vollständigen Empfang von `ECHO-<Nummer>!`
  dort. Nach zehn Warmups folgen 100 serielle Antworten. Das Kind
  schreibt jeweils noch CRLF. Dessen Empfang ist kein Endkriterium.
- **Durchsatz** beginnt vor der Anforderung `f`. Das Kind schreibt den
  vorbereiteten Block aus 10.000 Zeilen mit je 78 ASCII-Zeichen und CRLF.
  Der letzte Marker `line-10000!` am Client beendet die Zeitmessung.
  tmux kann Ausgaben zusammenfassen. Die 800.000 Byte beziehen sich auf
  das Kind. Die spätere Prüfung des Verlaufs gehört nicht zur Messzeit.

## Warum 971 von 1000 Verlaufszeilen belegt sind

tmux 3.8a verwirft bei erreichtem Limit beim normalen Scrollen ein Zehntel
der ältesten Zeilen auf einmal, hier 100. Siehe
[grid_collect_history](https://github.com/tmux/tmux/blob/3.8a/grid.c#L449)
und [Aufruf beim Scrollen](https://github.com/tmux/tmux/blob/3.8a/grid-view.c#L85).
Das Limit ist eine Obergrenze. Die sichtbaren Zeilen kommen hinzu.

In allen drei Läufen meldete `history_size` 971. Die getrennten Abfragen
`capture-pane -p -S - -E -1` und `capture-pane -p` lieferten folgende Bereiche.

| Bereich | Anzahl | Marker |
| --- | ---: | --- |
| Verlauf | 971 | 08991 bis 09961 |
| Sichtbarer Text | 39 | 09962 bis 10000 |
| Letzte Zeile | 1 | leer nach CRLF |

Die Probe prüft für alle 1010 erhaltenen Textzeilen jeweils Länge und
fortlaufenden Endmarker. Auch zwischen 09961 und 09962 fehlt kein Eintrag.
Ältere Zeilen wurden verdrängt. Der Test macht keine Aussage über deren
vollständige Anzeige beim Client oder über einen Neustart des Servers.
