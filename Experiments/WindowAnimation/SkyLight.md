# SkyLight und die Sichtbarkeit fremder Fenster

Können wir ein Fenster eines anderen Prozesses für einen inaktiven Workspace
ausblenden? Dieser Versuch vergleicht dieselben SkyLight-Aufrufe an einem
eigenen Fenster und an einem Fenster eines zweiten Prozesses. Beide verwenden
das gleiche AppKit-Testfenster. Der Versuch akzeptiert keine externen Fenster-IDs.

## Ausführen

```sh
cd Experiments/WindowAnimation
swift run -c release WindowAnimation --skylight
```

Der [Prototyp](README.md) benötigt Bildschirmaufnahme für die Messung und
Bedienungshilfen für den vorhandenen AX-Hilfsprozess. Alle Schreibzugriffe
auf die Fenster im Versuch erfolgen über SkyLight. SIP bleibt aktiv.
Die privaten Funktionen werden nur in diesem Modus dynamisch geladen.
Ihre Signaturen sind undokumentiert und können sich zwischen Systemversionen
ändern. Als Referenz dienen die Deklarationen in
[yabai](https://github.com/koekeishiya/yabai/blob/master/src/misc/extern.h),
[dessen Fensterfunktionen](https://github.com/koekeishiya/yabai/blob/master/src/osax/payload.m)
und [JankyBorders](https://github.com/FelixKratz/JankyBorders/blob/main/src/misc/extern.h).

## Messverfahren

1. Auf dem Hauptmonitor liegt eine weiße Fläche hinter einem dunklen
   Testfenster. ScreenCaptureKit erfasst einen Ausschnitt von 8 × 8 Punkten
   im Fensterinneren. Der Versuch reduziert ihn im Speicher auf einen Grauwert.
   Den Messbereich während des Laufs frei halten.
2. Nach dem ersten Bild liest der Versuch die ursprüngliche Transformation aus.
   Direkt nach dem Erzeugen des Fensters enthielt sie im Vorversuch noch keine
   Positionsverschiebung. Ein Zurücksetzen auf die Einheitsmatrix versetzte
   deshalb das Kontrollfenster.
3. Je Variante wartet der Versuch nach dem Aufruf 150 ms und misst erneut.
   Zusätzlich prüft er über Core Graphics, ob das Fenster gelistet ist,
   wo es liegt und welches Alpha es hat. Bei Transaktionen bedeutet
   `submitted` nur, dass der Commit aufgerufen wurde.
4. Nach dem Gegenbefehl müssen Rahmen, Alpha und Bildschirmstatus mit dem
   Ausgangszustand übereinstimmen. Der Grauwert darf um höchstens zehn Stufen
   abweichen. Erst dann beginnt die nächste Messung.

## Ergebnis

macOS 26.6.2 (25G83), Apple Silicon, SIP aktiv, Release-Build, drei Displays,
Hauptmonitor mit 60 Hz. Zwei vollständige Läufe lieferten identische Messwerte.
Der weiße Hintergrund hatte den Grauwert 255, das Fenster 23.

| SkyLight-Operation | Eigenes Fenster | Fenster im Hilfsprozess |
| --- | --- | --- |
| `SLSSetWindowAlpha` und `SLSTransactionSetWindowAlpha` | Alpha 0, weiß | Alpha 1, dunkel |
| `SLSOrderWindow` und `SLSTransactionOrderWindow` | Kein Listeneintrag, weiß | Weiter gelistet, dunkel |
| `SLSSetWindowTransform` und `SLSTransactionSetWindowTransform` | x = 5380, weiß | x = 1440, dunkel |
| `SLSMoveWindowWithGroup` und `SLSTransactionMoveWindowWithGroup` | x = 5240, weiß | x = 1440, dunkel |
| `SLSTransactionSetWindowSystemAlpha` | Alpha 1, dunkel | Alpha 1, dunkel |

Die rechte Bildschirmkante lag bei x = 5280. Das Ziel für Verschiebung
und Transformation lag 100 Punkte weiter rechts. Beim Verschieben des eigenen
Fensters blieben 40 Punkte seiner Breite auf dem Bildschirm. Ein weißer
Messpunkt allein belegt also kein vollständig verborgenes Fenster.

Am Hilfsprozess lieferten die direkten Aufrufe für Alpha, Transformation und
Verschiebung jeweils 0, der für die Fensterreihenfolge 1000. In allen neun
Fällen blieben Position, Alpha, Bildschirmstatus und Grauwert unverändert.
Alle 36 Rückprüfungen in beiden Läufen ergaben den ursprünglichen Zustand.
Die System-Alpha-Variante zeigte auch in der Kontrolle keine Wirkung und
erlaubt daher keine Aussage über einen Unterschied zwischen Prozessen.

## Folgerung

Für fremde Fenster scheiden die geprüften SkyLight-Schreibzugriffe als
verlässliche Grundlage für [Workspaces](../../Docs/Workspaces.md) auf diesem
System aus. Für eigene Apps bleibt das Ausblenden durch die besitzende App
vorgesehen. Beim [Parken per Accessibility](Parking.md) müssen wir weiterhin
Restkanten und Wiederherstellung untersuchen.

Der Versuch prüft einzelne Zeitpunkte und eine konkrete Systemkonfiguration.
Er isoliert weder die Ursache des Verhaltens noch die Wirkung von SIP.
Mauseingaben, Fokus und andere macOS-Versionen sind hier nicht untersucht.
