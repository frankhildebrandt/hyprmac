# Ghosttys Metal-Renderer nach einem Client-Abbruch

**Ein neuer Prozess kann den binären Zustand des laufenden PTY-Servers direkt
mit Ghosttys Metal-Renderer zeichnen.** Auf dem Testgerät stimmten schon im
ersten GPU-Readback alle 1.008.000 Pixel mit einem ohne Unterbrechung
beschriebenen Referenzterminal überein. Das Kind durfte erst nach der
Bildprüfung weiterschreiben. Die Messung endet im CPU-Speicher. Eine Ausgabe
auf einem Display wurde nicht untersucht.

## Reproduzieren

`prepare.sh` sammelt die Lizenztexte der Build-Abhängigkeiten vor dem
Aufräumen in `.build/native/ThirdParty.txt`. Der DMG-Build legt diese
Datei in den Ressourcen von HyprTerm ab.

Apple Silicon, macOS 26, Xcode mit Swift ab 6.2, Internet für `prepare.sh`
und Zugriff auf ein Metal-Gerät. Aus dem Repository-Stamm ausführen.
Die Kommandos verwenden ausschließlich synthetische Kinder mit privaten PTYs.
Es entstehen weder Fenster noch App-Instanzen. Es gibt keine globalen Eingaben.

```sh
cd Experiments/HyprTerm/GhosttyMetal
bash prepare.sh
swift build --scratch-path .build/verify -j 3
swift test --scratch-path .build/verify -j 3
xcrun swift-format lint --strict -r Package.swift Sources Tests
swift build --scratch-path .build/verify -c release -j 3
for trial in 1 2 3 4 5 6 7 8 9 10; do .build/verify/release/MetalProbe run || exit 1; done

cd ../GhosttyVT
swift build --scratch-path .build/verify -j 3
swift test --scratch-path .build/verify -j 3
xcrun swift-format lint --strict -r Package.swift Sources Tests
```

Ein einzelnes `MetalProbe run` führt beide Varianten aus. Es meldet die
Messwerte erst nach erfolgreicher Prüfung einschließlich Exit und Cleanup.
Ohne Metal-Gerät scheitert die Initialisierung. In der Entwicklungs-Sandbox
lieferte Ghostty `NoMetalDevice`, im regulären CLI-Prozess war die GPU verfügbar.

[prepare.sh](prepare.sh) verwendet die [Prüfsummen des VT-Versuchs](../GhosttyVT/prepare.sh)
für Zig 0.17.1 und [Ghostty vt-1.1.0](https://github.com/ghostty-org/ghostty/tree/58deb5fb92503433c9da25047f9e7932b0ef1a2c)
(`58deb5fb92503433c9da25047f9e7932b0ef1a2c`). Zuerst entsteht die
unveränderte Serverbibliothek unter `../GhosttyVT/.build/vt`. Erst dann
wendet das Skript den [lokalen Patch](Native/offscreen.patch) auf denselben
temporären Quellbaum an und baut die Clientbibliothek unter `.build/native`.
Zig prüft seine nachgeladenen Pakete anhand ihrer Paket-Hashes. Beim Verlassen
entfernt das Skript Quellen, Compiler und Zig-Cache. Nach dem Löschen eines
der beiden `.build`-Verzeichnisse oder nach Änderungen an der Brücke die
Vorbereitung wiederholen. [stamp.sh](stamp.sh) hält dafür die Prüfsummen der
Quellen und Ergebnisse fest. Es gibt keine systemweite Installation.

## Der Eingriff in Ghostty

Der Embed-Header `include/ghostty.h` bietet an dieser Revision keinen Weg,
einer Surface ein bestehendes `GhosttyTerminal` zu übergeben. Der normale
macOS-Pfad erwartet eine View, eine App-Runtime und einen eigenen Sitzungsaufbau.

- `PTYProbe` nutzt das [gemeinsame VTSession-Modul](../GhosttyVT/Sources/VTSession)
  mit der normalen statischen libghostty-vt. Der Server besitzt PTY, Parser,
  Verlauf und die einzige Rückleitung für Terminalantworten.
- `MetalProbe` bindet VT-C-API und Renderer in **einem** statischen Archiv
  zusammen. Der [Zig-Adapter](Native/hypr_metal.zig) leiht sich über
  `zigTerminal` das dekodierte Terminal aus diesem Build. Den Client erreichen
  der Snapshot und danach geordnete Bytes und Größenänderungen. Kein nativer
  Zeiger wechselt den Prozess. Der Client braucht weder PTY noch Text-Replay.
- Der Patch setzt für diesen Build die App-Runtime auf `none`. Die leere
  Mailbox verwirft Benachrichtigungen für Scrollbalken und Rendererstatus.
  Der Adapter verwendet einen seriellen I/O-Kontext, CoreText mit 16 Punkt,
  Display P3 und ausgeschaltetes VSync. `updateFrame` und `drawFrame(true)`
  laufen synchron. Das generische Rendern, die Glyphen und die Metal-Shader
  bleiben unverändert. Da der Offline-Compiler `metal` hier fehlte, lädt
  Ghostty `shaders.metal` über `newLibraryWithSource:options:error:`.
- Die Größe folgt dem Zellraster. Der Versuch erzeugt weder View noch Layer.
  Nach `waitUntilCompleted` stellt Ghosttys `present` bei erfolgreichem Abschluss
  die IOSurface-Textur bis zum nächsten Draw bereit. Der
  [GhosttyRenderer](Sources/GhosttySurface/GhosttyRenderer.swift) prüft
  `shared` und `bgra8Unorm` und verleiht die Textur für einen synchronen
  Aufruf. Darin kopiert der [Swift-Client](Sources/MetalProbe/Renderer.swift)
  die Pixel mit `getBytes` vollständig. Vor jedem Draw wird der vorherige
  Rückgabewert gelöscht.

Für den [Fensterversuch](../NativeWindow/README.md) meldet die Brücke die
tatsächliche Zellgröße in Pixeln und setzt die CoreText-Auflösung auf
72 dpi mal Skalierungsfaktor. Eine persönliche Monospace-Schrift und ihre
Größe werden bei der Erzeugung des Rasters an Ghostty übergeben. Die
eingebettete Schrift bleibt als Rückfall erhalten. Auf Wunsch lässt Ghostty
den normalen Zellhintergrund transparent. Explizite Zellfarben bleiben
deckend. Der CLI-Versuch bleibt bei 16 Punkt, 1× und deckendem Hintergrund.
Wer die Textur für einen GPU-Transfer nutzt, muss diesen vor der Rückgabe
abschließen. Ein verschachtelter Draw auf demselben Renderer schlägt fehl.

## Was der Versuch prüft

1. Der [Treiber](Sources/MetalProbe/Trial.swift) hält die Lebensdauer-Pipe des
   Servers offen. Das per `forkpty` gestartete [Kind](Sources/PTYProbe/Fixture.swift)
   meldet seine PID und 120×40 Zellen. Es schreibt 45 Verlaufszeilen, wechselt
   auf den Alternate Screen und wartet. Erst nach dem Metal-Bild mit `BEFORE`
   beendet der Treiber seinen Beobachter mit `SIGKILL` und wartet auf die
   Trennungsbestätigung.
2. Jetzt erst fordert der Treiber über die Pipe das farbige `AFTER Ω界` samt
   PID, `[00][01]`, sichtbarem Cursor in Zeile 9, Spalte 17 und einem offenen
   Parserzustand an. Der Server bestätigt die erwarteten Bytes nach dem
   Parsen. Das Kind wartet erneut. Der [neue Prozess](Sources/MetalProbe/Resume.swift)
   zeichnet direkt nach dem Dekodieren genau ein Bild. Bis dahin und während
   der Prüfung erhält er keine weiteren PTY-Bytes.
3. Ein separates Ghostty-Terminal verarbeitet denselben deterministischen
   VT-Strom ohne Snapshot. Der gesamte erste Frame muss identisch sein und sich von
   Leerbild und `BEFORE` unterscheiden. Die [Gegenproben](Sources/MetalProbe/Controls.swift)
   prüfen die weiße Cursorzelle gegen einen ausgeblendeten Cursor mit schwarzem
   Hintergrund und gleicher Nachbarzelle, Vorder- und Hintergrund gegen
   `#ff6020` und `#185080` sowie die Glyphen gegen `Ψ` und `語` gleicher Breite.
   Auch die PID ist Teil des Pixelvergleichs. Es gibt keine Zeitmarke im Bild.
4. Erst danach ergänzt das Kind `ESC [ 38;2;0;` um `255;0mR` für ein grünes
   `R` oder die ersten beiden UTF-8-Bytes von `界` um `0x8C`. Der
   [laufende Client](Sources/MetalProbe/Live.swift) prüft die Rohbytes und
   das neue Bild. Auf eine Taste folgen `[02]` bis `[29]`
   genau einmal und `CSI 6n`. Das Kind prüft die Antwort `CSI 9;17R` vom
   Server byteweise. Danach muss die nächste Steuertaste folgen. Der
   [Negativtest](Tests/MetalProbeTests/LiveTests.swift) sendet an dieser
   Stelle eine doppelte Taste oder ein zweites Antwortpräfix. Beides muss
   das Kind ablehnen.
5. Der Normalbildschirm und der obere Verlauf müssen jeweils mit der Referenz
   übereinstimmen. Genau ein leerer Rahmen bestätigt den Wechsel auf 80×24.
   Das Kind liest die PTY-Größe per `TIOCGWINSZ` und meldet sie zusammen mit
   der erneut per `getpid()` ermittelten PID.
   10×21 Pixel pro Zelle ergaben hier 1200×840 und danach 800×504 Pixel.
   Auf `q` muss der Server den Stream ohne weiteren Datenrahmen schließen.
   Eine zusätzliche Größenbestätigung macht den Lauf ungültig. Der Treiber
   prüft den Exitstatus 17 und das Entfernen von Socket und Sitzungsverzeichnis.

Ein [separater Test](Tests/MetalProbeTests/ProcessTests.swift) verbindet sich
mitten in der bereits laufenden Ausgabe. Er verlangt eine echte Teilfolge
der Marken im Snapshot und vergleicht den Rest bytegenau sowie beide
GPU-Bilder mit der Referenz. Das erste Referenzbild entsteht vor dem Start
der Ausgabe. Nur hier verteilt das Kind die Marken im Abstand von 20 ms.
Erreicht der Client den Server erst nach der letzten Marke, schlägt der
Test fehl. Die getrennten SGR- und UTF-8-Tests halten das Kind dagegen an
der Parsergrenze an. Eine Wiederverbindung mitten in einer unvollständigen
Sequenz bei gleichzeitig fortlaufender Ausgabe ist noch nicht geprüft.

## Messung vom 18. Dezember 2026

Apple M5 Pro, arm64, macOS 26.6.2 (25G83), SIP aktiv, Xcode 27.3,
Swift 6.4.4 Release, Zig ReleaseFast. Reihe A lief aus dem Worktree
(`abc9ee9`), Reihe B nach einem vollständigen Neuaufbau aus einem Git-Export
beider Pakete (`1f15e47`, identischer Code). Jede Reihe umfasst zehn serielle
Aufrufe wie oben, je Variante zehn neue Sitzungen und Clients. Alle 40
Übergaben bestanden. Median und Spannweite in Millisekunden aus der auf
0,001 ms gerundeten CLI-Ausgabe, ohne Ausreißerfilter.

| Intervall | Reihe | SGR | UTF-8 |
| --- | :---: | ---: | ---: |
| `attach` | A | 0,176 (0,151–0,216) | 0,173 (0,160–0,245) |
| | B | 0,258 (0,226–0,362) | 0,241 (0,208–0,318) |
| `first` | A | 26,528 (24,650–35,387) | 27,149 (24,760–32,544) |
| | B | 36,695 (34,812–41,687) | 36,877 (32,717–50,120) |
| `launch-to-frame` | A | 30,539 (28,265–39,621) | 31,002 (28,595–36,332) |
| | B | 42,036 (39,635–48,098) | 42,068 (37,572–55,990) |
| `warm` | A | 1,275 (1,091–1,536) | 1,376 (1,109–1,982) |
| | B | 1,766 (1,459–2,117) | 1,795 (1,387–2,239) |

- `attach` beginnt direkt vor dem Socket-Aufbau und endet nach dem Dekodieren.
- `first` beginnt direkt danach und umfasst die Renderer-Initialisierung,
  die Anforderung der Shader-Kompilierung aus dem Quelltext, das Zeichnen,
  die GPU-Wartezeit und das vollständige Auslesen. Die Uhr stoppt vor Aufbau
  und Vergleich der Referenz. Geprüft wird nachträglich genau dieses Bild.
- `launch-to-frame` beginnt im Treiber unmittelbar vor `Process.run()` und
  endet am selben Readback. Es **enthält** `attach` und `first`. Beide Prozesse
  verwenden `DispatchTime.uptimeNanoseconds` auf demselben Mac.
- `warm` umfasst das nächste Zeichnen und Auslesen im selben Renderer nach
  Verarbeitung der Fortsetzungsbytes. Transport und Parsing liegen davor.

Jede Messung beginnt mit einem neuen Clientprozess auf einem bereits
vorbereiteten System. Der Beobachter hat unmittelbar zuvor mit demselben
Renderer ein Bild gezeichnet. Treiber und CoreText können daher Ergebnisse
wiederverwenden. Jeder Aufruf prüft zuerst SGR, dann UTF-8. Die Messreihen
erlauben keine Aussage über den ersten Start nach einem Neustart von macOS
oder über einen Geschwindigkeitsunterschied zwischen den beiden Varianten.

Die Systemlast war unkontrolliert. In einer früheren Reihe vor der direkten
CoreVideo-Verlinkung vergingen zwischen Prozessstart und Bild bis zu 74 ms.
Die Werte sind keine Leistungszusage.

## Grenzen

Der Patch ist an interne Strukturen genau dieser Revision gebunden. Beide
Bildpfade verwenden Ghostty. Die Gegenproben decken ausgewählte Bildfehler
ab, gemeinsame Fehler des Renderers bleiben möglich. Darstellung über den
WindowServer, Eingabe- und Displaylatenz, andere Schriften und Farbräume,
Grafikprotokolle und längere Lasttests bleiben offen. Es gelten die
[Transportgrenzen des VT-Versuchs](../GhosttyVT/README.md#grenzen) mit
einem Client pro Server, 8 MiB je Rahmen und 64 KiB Parserfortsetzung.
Der Server beendet sich bei geschlossener Lebensdauer-Pipe oder nach
30 Sekunden Inaktivität. Die CLI-Hilfsprozesse `watch` und `resume` setzen
jeweils einen eigenen 30-Sekunden-Timer. Er begrenzt auch das Warten auf die
GPU. Ein Abbruch liefert keinen gültigen Messwert. Ein Serverausfall ist
nicht abgedeckt.
