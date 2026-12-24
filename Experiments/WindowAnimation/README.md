# WindowAnimation

Erster Versuch auf Apple Silicon ab macOS 26. Das Programm öffnet auf dem
Hauptbildschirm für wenige Sekunden eigene Testfenster, meldet die Messwerte
im Terminal und beendet sich. Die Fenster ignorieren Mausklicks. Das Punktraster
und die Größenangabe machen Änderungen der Inhaltsfläche sichtbar.

Der [Parkversuch](Parking.md) prüft mit einem eigenen Hilfsprozess, wie viel
von einem Fenster am Bildschirmrand auf den angeschlossenen Monitoren bleibt.
Der [SkyLight-Versuch](SkyLight.md) vergleicht private Fensteroperationen
am eigenen Fenster und an dem eines zweiten Prozesses.

Der abgeschlossene [Live-Test](LiveTest.md) veränderte vorübergehend drei
ausdrücklich ausgewählte Fenster laufender Anwendungen. `--live` bewegte sie
direkt per Accessibility. `--snapshot` nahm bei Bedarf Bilder auf, `--stream`
hielt sie über drei laufende SCStreams bereit. Beide animierten Standbilder und
setzten die Ziele einmalig. Diese drei Modi sind entfernt, ihr Code steht im
[letzten Stand mit Live-Test](https://github.com/frankhildebrandt/hyprmac/tree/ae640721aea0ae7c5b6b5fc7d8a78716f600e399/Experiments/WindowAnimation).

Der [Overlay-Versuch](ParkingOverlay.md) vergleicht die Pixel in den freien
Monitorecken vor dem Parken, mit abgedecktem Fensterrest und nach einem
Wechsel des Hintergrunds.
Der [SCStream-Versuch](ParkingStream.md) misst den Versatz bei bewegtem
Hintergrund sowie die Last bei Bewegung und Stillstand.
Der [adaptive Versuch](AdaptiveParking.md) prüft Abschalten und Wiederanlauf
im direkten Vergleich mit einem dauerhaft laufenden Stream.

## Ausführen

Die Befehle setzen Xcode mit Swift 6.2 oder neuer voraus und starten im
Stammverzeichnis des Repositorys.

```sh
cd Experiments/WindowAnimation
swift test
swift run -c release WindowAnimation reverse 500 ease
swift run -c release WindowAnimation --ax resize 500 ease
```

`swift test` prüft die zeitabhängige Geometrie ohne Fenster. Für vergleichbare
Messungen nach dem Release-Build die Binärdatei direkt starten.

```text
.build/release/WindowAnimation [--ax] [move|resize|reverse|swap|grid] [Dauer-in-ms] [ease|linear]
```

Ohne Argumente läuft `reverse 650 ease`. Die Dauer einer Strecke darf zwischen
50 und 5000 ms liegen. `ease` verwendet die kubische Bézier-Kurve
`(0.25, 0.1, 0.25, 1)`. Der Display-Link gibt die Zielzeit des nächsten
Frames vor. Versäumte Zwischenziele werden übersprungen.

| Versuch | Ablauf |
| --- | --- |
| `move` | Ein Fenster horizontal verschieben |
| `resize` | Ein Fenster bei fester linker oberer Ecke vergrößern |
| `reverse` | Nach der halben Dauer umkehren und in einer vollen Dauer zurückfahren |
| `swap` | Zwei Fenster tauschen, nur AppKit |
| `grid` | Vier Fenster im Uhrzeigersinn neu anordnen, nur AppKit |

Im Standardmodus setzt AppKit die Fensterrahmen direkt. Mit `--ax` startet
das Programm eine zweite Kopie von sich selbst und adressiert nur deren
einziges Fenster über die Prozess-ID. Für diesen Modus muss der startende
Prozess Zugriff auf die Bedienungshilfen haben. Fehlt der Zugriff, bricht
der Versuch ohne Berechtigungsdialog ab. SIP bleibt aktiviert.

## Messwerte lesen

- `ticks` zählt die verarbeiteten Display-Link-Aufrufe während der Bewegung.
- `interval_p95_ms` ist das 95. Perzentil der Abstände zwischen diesen Aufrufen.
- `apply_p95_ms` misst das 95. Perzentil der Zeit für Interpolation und
  synchrone Fensteraufrufe je Tick über alle beteiligten Fenster.
- `max_final_error_pt` ist die größte absolute Abweichung in Position oder
  Größe, 350 ms nach dem letzten Auftrag. Über einem Punkt endet der Versuch
  mit Fehlerstatus. Bei `reverse` muss auch die zurückgelesene horizontale
  Entfernung am Wendepunkt (`turnaround_distance_pt`) größer als ein Punkt sein.

## Erster Durchlauf

macOS 26.6.2, Apple Silicon, SIP aktiv, maximal 60 Hz laut AppKit,
Release-Build, 500 ms, `ease`. Je Szenario ein Lauf.

| Modus | Versuch | Ticks | Abstand p95 (ms) | Aufwand p95 (ms) |
| --- | --- | ---: | ---: | ---: |
| AppKit | move | 31 | 20,75 | 0,23 |
| AppKit | resize | 31 | 20,60 | 0,70 |
| AppKit | reverse | 46 | 20,47 | 0,26 |
| AppKit | swap | 31 | 20,81 | 0,27 |
| AppKit | grid | 31 | 21,32 | 0,30 |
| AX | move | 31 | 20,12 | 0,35 |
| AX | resize | 31 | 18,86 | 1,09 |
| AX | reverse | 46 | 20,20 | 0,39 |

Die größte Abweichung am Ende betrug in jedem Lauf 0,5 Punkte. Am Wendepunkt
hatte das Fenster über AppKit 401 Punkte und über AX 396 Punkte zurückgelegt.

**Aussagegrenze.** Die Messung belegt die erreichte Geometrie für diese
Testfenster. Sie erfasst weder tatsächlich präsentierte Bilder noch CPU-Last
oder Eingabeverzögerungen. Die AX-Aufrufe laufen zur Messung synchron im
Display-Link-Callback. Eine langsame Ziel-App könnte ihn blockieren.
Das Testfenster zeichnet nur wenig Inhalt. Für Aussagen über flüssige
Animationen fehlen noch Versuche mit aufwendigen Inhalten und eine unabhängige
Messung der sichtbaren Bildwechsel. Weitere Fragen stehen im
[Versuchsplan](../../Docs/Animations.md).
