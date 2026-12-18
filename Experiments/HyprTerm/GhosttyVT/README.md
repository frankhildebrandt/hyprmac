# HyprTerm mit eigenem PTY-Server und libghostty-vt

**Ein neuer Prozess kann eine laufende Sitzung übernehmen.** Der Server behält
die PTY und den Terminalzustand. Ein frischer Client bekommt einen binären
Snapshot und verarbeitet anschließend die laufenden PTY-Bytes. Der Versuch
prüft die Übergabe mit zwei Instanzen derselben libghostty-vt. Der
[separate Metal-Versuch](../GhosttyMetal/README.md) prüft das erste GPU-Bild
nach der Übernahme mit Ghosttys internem Renderer.

Der [native Fensterversuch](../NativeWindow/README.md) nutzt dasselbe
SwiftPM-Modul `VTSession` mit frei wählbarem Zellraster, Zellmaßen in
Pixeln und dem Cursor-Modus des Terminals. Nur die VT-Instanz an der PTY aktiviert
die Antwortfunktion und holt die Antworten mit `takeReplies()` ab. Der
CLI-Versuch behält seine festen Größen 120×40 und 80×24.

## Reproduzieren

Auf Apple Silicon ab macOS 26 mit Xcode und Swift 6.2 oder neuer aus dem
Repository-Stamm ausführen. Die Tests starten nur eigene synthetische Prozesse
mit privaten PTYs. Sie benötigen weder Fenster noch Eingabeereignisse.

```sh
cd Experiments/HyprTerm/GhosttyVT
bash prepare.sh
swift build --scratch-path .build/verify
swift test --scratch-path .build/verify
xcrun swift-format lint --strict Package.swift Sources/Probe/*.swift Sources/VTSession/*.swift Tests/ProbeTests/*.swift
swift build --scratch-path .build/verify -c release
for trial in 1 2 3; do .build/verify/release/Probe benchmark || exit 1; done
```

[prepare.sh](prepare.sh) prüft die SHA-256-Werte von
[Zig 0.17.1 für macOS arm64](https://ziglang.org/download/index.json) und dem
[Ghostty-Quellarchiv für vt-1.1.0](https://github.com/ghostty-org/ghostty/tree/58deb5fb92503433c9da25047f9e7932b0ef1a2c).
Zig lädt die per Paket-Hash festgelegten Abhängigkeiten nach. Compiler, Quellen
und Zig-Cache liegen im temporären Arbeitsverzeichnis. Die Header und Bibliotheken
landen unter `.build/vt`. SwiftPM bindet das statische Archiv in dasselbe
Programm für alle Prozessrollen ein. Nach dem Löschen von `.build` die Vorbereitung
wiederholen. Es gibt keine systemweite Installation.

## Ablauf und Beobachtungen

- Der Treiber startet den Server. Dieser startet per `forkpty` und `execve`
  das synthetische Kind auf 120×40 Zellen. Das Kind setzt Raw-Modus ohne Echo.
  Es führt keine Shell, Agenten oder beliebigen Befehle aus.
- Der Server liest die PTY auch bei getrennter Verbindung. Eine serielle
  `poll`-Schleife verarbeitet PTY-Daten, Resize und Attach. Die erste Nachricht
  an den neuen Client enthält alle zuvor verarbeiteten Bytes als Zustand.
  Während des Exports gepufferte PTY-Bytes folgen danach auf demselben Socket.
  Ein 32-Bit-Längenfeld in Netzwerk-Bytefolge trennt die Nachrichten.
  Der Test mit laufender Ausgabe prüft die 100 nummerierten Zeilen über
  die Grenze zwischen Snapshot und Live-Daten hinweg auf Reihenfolge und Anzahl.
- Nach `SIGKILL` des beobachtenden Clients sieht der nächste Client die
  ursprüngliche Kind-PID sowie `AFTER 界` anstelle von `BEFORE`. Ein neuer
  monotoner Zeitstempel im Bild belegt Ausgabe während der Trennung. Der
  Alternate Screen bleibt aktiv, Bracketed Paste eingeschaltet und der
  Cursor in Zeile 9, Spalte 17 ausgeblendet. Der normale Bildschirm mit
  der ursprünglichen Startmeldung kehrt beim Verlassen des Vollbilds zurück.
- Beim Abbruch mitten in einer großen Ausgabe erkennt der Server die
  Trennung entweder beim Lesen oder beim Schreiben. In beiden Fällen
  erhält der Treiber eine Bestätigung. Der Regressionstest trennt nach
  der ersten Marke `[0000]`, verbindet sich erneut, wartet auf `[9999]`
  und prüft das Echo einer einzelnen Eingabe.
- Wie im [Snapshot-Leitfaden](https://lib.ghostty.org/vt/guide-snapshots.html)
  beschrieben, aktiviert der Server vor dem ersten Byte die Parserfortsetzung
  mit einem Limit von 64 KiB. Geteiltes UTF-8 für `界` und eine vor dem
  Snapshot begonnene SGR-Sequenz (`ESC [ 1`, dann `mB`) ergeben das vollständige
  Zeichen bzw. ein B mit aktivem Fettdruck. Größere unvollständige Sequenzen
  und Kompatibilität zwischen verschiedenen Bibliotheksversionen sind offen.
- Nur der Server registriert den Callback für PTY-Antworten. Das Kind fragt
  mit `CSI 6n` die Cursorposition ab und prüft exakt `CSI 9;17R` vor der
  nächsten Eingabe. Ein zweites Antwortpräfix würde den Test abbrechen.
  Ein separater Test prüft nach erneutem Attach genau ein Echo pro Taste.
- Ein reserviertes Nullbyte fordert den einzigen Test-Resize auf 80×24 an.
  Der Server setzt `TIOCSWINSZ` und passt Ghostty an. Ein leerer Datenrahmen
  übermittelt dem Client dieselbe Änderung in Reihenfolge. Das Kind prüft
  die PTY-Größe per `TIOCGWINSZ`. Live-Client und neuer Snapshot melden 80×24.
- Das Kind endet auf `q` mit Status 17. Der Server wartet mit `waitpid`,
  übernimmt den Status und entfernt den Socket. Der Treiber verwaltet pro
  Sitzung ein eigenes Verzeichnis mit Modus 0700 und eine Lebensdauer-Pipe.
  Ihr Ende oder 30 Sekunden Inaktivität beenden den Testserver samt Kind.
- Für den fensterlosen Metal-Versuch ist der Sitzungsablauf als lokales
  SwiftPM-Modul `VTSession` verfügbar. Nach bestätigter Trennung kann der
  Treiber über die Lebensdauer-Pipe das synthetische Kind mit einem Byte
  weiterschalten. Das zweite Byte gibt die Länge der erwarteten Ausgabe
  an (1 bis 255 Byte). Der Server bestätigt diesen Präfix erst nach dem
  Parsen über seine Ereignis-Pipe. So kann der nächste Snapshot gezielt
  mitten in einer Sequenz beginnen. Der Client-Socket bleibt unverändert.

## Erste Messungen vom 18. Dezember 2026 (eda47a7)

Apple M5 Pro, arm64, macOS 26.6.2 (25G83), SIP aktiv, Swift 6.4.4 Release,
libghostty-vt 1.1.0 mit Zig ReleaseFast. Drei aufeinanderfolgende Läufe,
jeweils eine neue Sitzung. Alle Zeitangaben in Millisekunden, gemessen mit
`DispatchTime.uptimeNanoseconds`. Perzentile nach Nearest Rank, ohne
Ausreißerfilter. Die Dezimalstellen geben die Messwerte wieder, die Streuung
zwischen Läufen zeigt die begrenzte Reproduzierbarkeit.

| Messung | Lauf 1 | Lauf 2 | Lauf 3 |
| --- | ---: | ---: | ---: |
| Echo p50 | 0,034459 | 0,017750 | 0,028708 |
| Echo p95 | 0,050584 | 0,042084 | 0,044041 |
| Attach im laufenden Prozess p50 | 0,059042 | 0,066375 | 0,082333 |
| Attach im laufenden Prozess p95 | 0,131375 | 0,083708 | 0,112542 |
| Frischer CLI-Prozess p50 | 4,038250 | 4,163958 | 4,096583 |
| Frischer CLI-Prozess p95 | 4,242959 | 4,763584 | 4,402959 |
| 800.000 Bytes bis zur letzten sichtbaren Marke | 5,776542 | 10,760875 | 8,383708 |
| Durchsatz in MB/s (dezimal) | 138,49 | 74,34 | 95,42 |
| Server-RSS in KiB | 6.896 | 6.880 | 6.880 |
| Kind-RSS in KiB | 11.520 | 11.520 | 11.552 |
| Treiber-RSS in KiB | 8.640 | 8.752 | 8.640 |

**Echo.** Nach zehn Aufwärmrunden sendet der Client 100-mal seriell ein ASCII-`e`.
Die Uhr läuft vom Senden bis zum vollständigen Empfang einschließlich Verarbeitung
im Client-Terminal. Das Kind schreibt jeweils CRLF und eine eindeutige sichtbare
Sequenz von `[E1]` bis `[E110]`. Der Treiber vergleicht jede Antwort bytegenau.

**Attach.** Beide Reihen verwenden denselben ruhenden Alternate Screen mit
`FULL 界 pid=<PID>` und dem normalen Bildschirm im Hintergrund. 20-mal öffnet
der laufende Treiber einen neuen Socket, dekodiert den vollständigen Snapshot
und prüft den formatierten Text. Danach startet er 20-mal einen frischen
CLI-Client. Gemessen wird ab unmittelbar vor `Process.run()` bis zum Empfang
des vollständigen Markers über eine Pipe im Treiber. Prozessende und
Trennungsbestätigung liegen außerhalb der Messung. Der CLI-Client braucht keine
weitere PTY. Ein Vergleich mit einem Attach über eine zusätzliche PTY muss
diesen Unterschied berücksichtigen. Betriebssystem-Caches bleiben warm.

**Speicher und Durchsatz.** Nach bestätigter Trennung des letzten Clients,
vor dem Durchsatztest, erfasst `proc_pidinfo` die residenten Bytes je Prozess.
Gemeinsam genutzte Seiten können mehrfach erscheinen. Das Kind hält die
Testdaten bereits im Speicher. Zurück auf dem normalen Bildschirm fordert
der Client per Taste 10.000 Zeilen mit je 72 ASCII-`x`, sechsstelliger
Markierung einschließlich Klammern und CRLF an. Die Zeit endet nach allen
800.000 Bytes mit der formatierten letzten Marke `[9999]`. Anschließend
prüft der Treiber jede erhaltene Zeilenlänge und Nummer. In allen drei Läufen
blieben 212 nichtleere Zeilen von 9788 bis 9999 in Verlauf und Bildschirm
zusammen erhalten. Ghostty kürzt den Verlauf seitenweise, daher sind die
konfigurierten 128 Verlaufszeilen ein Richtwert.

## Kontrollmessungen nach dem Review

Im ersten Aufbau folgte auf die Startmarke `NORMAL` noch ein Zeilenumbruch.
Bei getrennten PTY-Lesevorgängen konnten dessen Bytes in die Messung der
800.000 Bytes geraten. Jetzt endet die Vorbereitung exakt mit der Marke.
Ein Test prüft die Grenze anhand der nächsten Echozeile. Dadurch bleibt
eine Zeile weniger im Verlauf. Alle sechs Kontrollläufe enthielten 211
lückenlose Zeilen von 9789 bis 9999.

Zwei Serien zu je drei Läufen auf demselben Mac. Alle Zeiten in ms,
jeweils p50 und p95 für Echo und Verbindungsaufbau. Die erste Serie startete
kurz nach dem Start eines anderen Swift-Builds. Die Systemlast war in
beiden Serien unkontrolliert. Die Streuung erlaubt keine feste Leistungszusage.

| Lauf | Echo | Laufender Client | Neuer CLI-Prozess | 800.000 Bytes | Server-RSS in KiB |
| --- | ---: | ---: | ---: | ---: | ---: |
| A1 | 0,034625 / 0,067209 | 0,126000 / 0,251250 | 3,929250 / 12,246458 | 62,043584 | 6.992 |
| A2 | 0,019750 / 0,055416 | 0,054417 / 0,080667 | 3,738333 / 5,819167 | 21,991375 | 6.928 |
| A3 | 0,028125 / 0,483375 | 0,086250 / 0,151416 | 3,687417 / 8,122583 | 46,968417 | 6.944 |
| B1 | 0,019167 / 0,025042 | 0,060875 / 0,087792 | 3,447583 / 4,658625 | 8,587917 | 6.912 |
| B2 | 0,018166 / 0,025792 | 0,056875 / 0,076875 | 3,618833 / 7,732458 | 6,578583 | 6.944 |
| B3 | 0,022250 / 0,030167 | 0,072250 / 0,118875 | 4,083542 / 6,065875 | 7,398459 | 6.912 |

## Grenzen

Das isolierte Experiment hat genau einen aktiven Client und einen Server
pro Sitzung. Langsame Leser können die Schleife bis zum Socket-Timeout
blockieren. Die Größe eines empfangenen Rahmens ist auf 8 MiB begrenzt.
Es gibt keine Wiederherstellung nach Serververlust, keine allgemeine
Eingabekodierung und keine produktive Zugriffskontrolle oder Command API.
Geprüft sind synthetische Terminaldaten und der lokale Transport. Reale
Coding-Agents, Shell-Integration, Grafikprotokolle, AppKit, Metal, Bildaufbau
und wahrgenommene Eingabelatenz liegen außerhalb dieses Versuchs.
