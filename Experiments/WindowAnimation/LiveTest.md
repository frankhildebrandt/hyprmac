# Live-Test mit drei echten Fenstern

Alle drei Modi verschieben und skalieren drei offene Fenster. Sie benötigen
Zugriff auf die Bedienungshilfen. `--snapshot` und `--stream` brauchen zusätzlich
die Berechtigung zur Bildschirmaufnahme. Die normalen Tests bleiben davon getrennt.

```text
.build/release/WindowAnimation --live DISPLAY MS ID1 ID2 ID3
.build/release/WindowAnimation --snapshot DISPLAY MS ID1 ID2 ID3
.build/release/WindowAnimation --stream DISPLAY MS ID1 ID2 ID3
```

- `DISPLAY` zählt ab 1 in der aktuellen Reihenfolge von `NSScreen.screens`.
- `MS` ist die Dauer pro Bewegung von 100 bis 2000 ms.
- Die drei IDs sind aktuelle numerische WindowServer-IDs. Keine Prozess-IDs
  oder gespeicherten Werte eines früheren Laufs verwenden. Die Fenster müssen
  vollständig auf dem gewählten Display liegen und über Prozess und Geometrie
  eindeutig einem normalen, veränderbaren AX-Fenster zuzuordnen sein.

Das Experiment merkt sich die Ausgangsrahmen, ordnet die Fenster untereinander
an, tauscht ihre Plätze zyklisch und reduziert die Breite auf 80 %. Danach
setzt es die Ausgangsrahmen zurück und prüft das Ergebnis über den WindowServer.
Währenddessen die Fenster nicht selbst bewegen. Bei Ctrl+C versucht der Prozess
ebenfalls die Wiederherstellung. Ein harter Prozessabbruch kann sie verhindern.

## Beobachtung auf Monitor 3

macOS 26.6.2, SIP aktiv, Hochformat mit 1440 × 2560 Punkten bei 60 Hz,
Release-Build und Bézier-Kurve `ease`. Je ein Durchlauf pro Variante.

Im ersten Versuch mit seriellen AX-Aufrufen im Display-Link-Callback gab es
beim Anordnen in 500 ms nur vier Aufrufe. Beim Resize von vzctl kam
`kAXErrorCannotComplete` zurück. Das Experiment brach ab und stellte die
ursprüngliche Anordnung wieder her.

Für die folgenden Läufe bekam jedes Fenster einen eigenen Actor. Während eines
laufenden Auftrags überspringt dieses Fenster weitere Ticks. Am Ende erhält es
sein endgültiges Ziel. Zugleich wurde das AX-Zeitlimit von 300 auf 750 ms
erhöht. Der Vergleich isoliert die beiden Änderungen daher nicht.

| App | Bewegung | Verschiedene Rahmen in 500 ms (30 Abfragen) | In 180 ms (11 Abfragen) | Verspätung bei 180 ms |
| --- | --- | ---: | ---: | ---: |
| vzctl | Anordnen | 4 | 2 | 291 ms |
| Teams | Anordnen | 18 | 2 | 28 ms |
| Grok Bot | Anordnen | 24 | 9 | 0 ms |
| vzctl | Verschieben | 10 | 4 | 60 ms |
| Teams | Verschieben | 26 | 11 | 0 ms |
| Grok Bot | Verschieben | 26 | 10 | 0 ms |
| vzctl | Breite ändern | 3 | 2 | 270 ms |
| Teams | Breite ändern | 12 | 5 | 39 ms |
| Grok Bot | Breite ändern | 29 | 10 | 0 ms |

`distinct_bounds` zählt unterschiedliche Rahmen, die der WindowServer während
der geplanten Zeit vor den jeweiligen Schreibaufträgen meldete. Der erste
Rahmen kann der Ausgangszustand sein. `late_ms` misst die positive Differenz
zwischen der Rückkehr des letzten Auftrags und dem geplanten Endzeitpunkt.
Die Messung erfasst weder präsentierte Bilder noch die Aktualität des Inhalts.

In beiden Läufen erreichten alle drei Fenster bei der Nachprüfung 350 ms nach
dem letzten abgeschlossenen Auftrag die jeweiligen Ziele exakt. Auch die
ursprünglichen Rahmen stimmten anschließend wieder.

## Snapshot-Test

Gleiche Fenster, gleiches Display und je ein Lauf pro Dauer. Vor jeder Phase
nimmt ScreenCaptureKit die drei ausgewählten Fenster einzeln und parallel
auf, auch verdeckte Bereiche. Die Bilder bleiben im Arbeitsspeicher. Ein
nicht aktivierendes Panel verdeckt den Übergangsbereich mit schwarzem Hintergrund.
Die Zwischenräume sind dadurch schwarz, Mausklicks erreichen die Fenster dort
währenddessen nicht. Core Animation skaliert und verschiebt die Standbilder.
Beim Resize wird der Inhalt dabei gestreckt, bis die echten Fenster übernehmen.

Jede App erhält genau einen Zielauftrag pro Phase, bei Bedarf
mit getrennten AX-Aufrufen für Größe und Position. Das Panel verschwindet nach
Animationsende, sobald alle Aufträge zurückgekehrt sind und der WindowServer
alle Zielrahmen mit maximal einem Punkt Abweichung meldet. Bei beiden Läufen
stimmten alle Ziele nach der Nachprüfung und alle Ausgangsrahmen nach dem
Zurücksetzen exakt. Es gab keine AX-Timeouts.

| Dauer | Bewegung | Aufnahme | Vorlauf inkl. Aufnahme | Übergabe nach Ende | Verschiedene Rahmen je Layer / Abfragen |
| ---: | --- | ---: | ---: | ---: | ---: |
| 500 ms | Anordnen | 176 ms | 223 ms | 10 ms | 29 / 29 |
| 500 ms | Verschieben | 119 ms | 163 ms | 17 ms | 30 / 30 |
| 500 ms | Breite ändern | 124 ms | 165 ms | 16 ms | 30 / 30 |
| 180 ms | Anordnen | 158 ms | 203 ms | 82 ms | 10 / 10 |
| 180 ms | Verschieben | 122 ms | 160 ms | 20 ms | 10 / 10 |
| 180 ms | Breite ändern | 122 ms | 162 ms | 40 ms | 10 / 10 |

- `capture_ms` umfasst Berechtigungsprüfung, Fensterliste und alle drei Bilder.
  Eine separate Messung bei unveränderter Geometrie ergab beim ersten Aufruf
  10, 28 und 153 ms, bei drei weiteren jeweils 8–9, 23–28 und 83–93 ms.
- `planned_start_ms` reicht vom Beginn der Vorbereitung bis zum geplanten
  Start inklusive 33 ms bewusstem Vorlauf für das Panel. Der Zeitpunkt des
  ersten sichtbaren Bildes wurde nicht gemessen.
- `reveal_late_ms` endet beim Ausblenden des Panels. Die Bestätigung der
  Geometrie sagt nichts darüber aus, ob der Inhalt schon neu gezeichnet ist.
- `distinct_bounds` zählt hier Rahmen aus Core Animations Präsentationslayer.
  Im direkten Test stammen die Werte vom WindowServer. Die Abfragen beider
  Modi messen keine sichtbaren FPS. Bei 180 ms lag der p95-Abstand zwischen
  den Snapshot-Abfragen bei 31–32 ms, bei 500 ms bei 17 ms.

Beim Anordnen mit 180 ms dauerte es von der Vorbereitung bis zum Ausblenden
des Panels rund 465 ms. Die Bewegung entkoppelt sich von langsamen AX-Aufrufen,
der Vorlauf bleibt spürbar.

## SCStream-Test

`--stream` startet pro Fenster einen SCStream mit maximal 30 Bildern pro
Sekunde und einer Queue-Tiefe von drei. Die App hält den letzten nutzbaren
Pixelpuffer fest. Bei unverändertem Inhalt bleibt er erhalten. Bei leerem,
angehaltenem oder gestopptem Stream verwirft die App das Bild. Je Übergang
wandelt VideoToolbox die drei Puffer einmalig in CGImages um. Das gleiche
Panel wie im Snapshot-Test animiert die Standbilder. Die Streams behalten
ihre Ausgabegröße vom Start, auch wenn sich die Fenstergröße ändert.

Die CLI misst zunächst eine Sekunde ohne Aufnahme und nach dem Aufwärmen
1,5 Sekunden mit Streams ohne Bewegung. Die drei ersten Bilder lagen nach
388 bzw. 392 ms vor, inklusive Berechtigungsprüfung und Fenstersuche.
Diese einmaligen Kosten und die Messpausen sind im Vorlauf unten ausgeklammert.
Im ersten Versuch enthielt der Vorlauf wie beim Snapshot-Test 33 ms für das Panel.
Die Umwandlung aller drei Bilder brauchte zusammen 0,02–0,06 ms pro Übergang.

| Dauer | Bewegung | Bildalter beim Abruf | Geplanter Vorlauf | Übergabe nach Ende | Verschiedene Rahmen je Layer / Abfragen |
| ---: | --- | ---: | ---: | ---: | ---: |
| 180 ms | Anordnen | 11–30 ms | 55 ms | 69 ms | 10 / 10 |
| 180 ms | Verschieben | 6–22 ms | 35 ms | 9 ms | 10 / 10 |
| 180 ms | Breite ändern | 26–28 ms | 35 ms | 40 ms | 10 / 10 |
| 500 ms | Anordnen | 17–29 ms | 51 ms | 18 ms | 30 / 30 |
| 500 ms | Verschieben | 2–31 ms | 37 ms | 7 ms | 29 / 29 |
| 500 ms | Breite ändern | 4–12 ms | 39 ms | 13 ms | 30 / 30 |

Je ein Lauf mit vzctl, Teams und Grok Bot auf Monitor 3. `age_ms` nutzt den
Zeitstempel des Frames in der Reihenfolge der Fenster-IDs. Alle Fenster
erreichten ohne AX-Timeout ihre Ziele und danach exakt die Ausgangsrahmen.
Bei 180 ms lagen die p95-Abstände der Layer-Abfragen bei 30–31 ms,
bei 500 ms bei rund 17 ms. Sichtbare FPS und Bildqualität bleiben offen.

### Ressourcen

| Phase | CPU des Testprozesses (100 % = ein Kern) | Physischer Footprint am Phasenende |
| --- | ---: | ---: |
| Vor Aufnahme | 0,05 % | 7,5 MiB |
| Streams ohne Bewegung | 1,58–1,60 % | 8,7–8,8 MiB |
| Drei Übergänge inkl. Pausen | 2,88–3,12 % | 11,5–11,6 MiB |

Die drei bereitgehaltenen Pixelpuffer umfassten zusammen 25,09 MiB.
Geteilte Oberflächen, weitere Puffer und Kosten des WindowServers sind dem
Prozess nur teilweise zugeordnet. Puffergröße und Footprint lassen sich
daher nicht einfach addieren. Der GPU-Zähler des Prozesses blieb bei null.

### Zusätzlicher Leerlauftest

Ein separater lokaler Messlauf ließ die drei Fenster unverändert. Nach
jeweils 0,8 Sekunden Wartezeit folgten 15 Abfragen über rund 2,8 Sekunden
je Phase. Die Varianten nutzten dieselben Filter und Puffergrößen. Für den
10-Hz-Versuch wurde nur `minimumFrameInterval` auf 1/10 s erhöht. Der
Prototyp verwendet weiterhin 1/30 s.

| Phase in Messreihenfolge | CPU des Testprozesses | Bildalter Median / p95 | GPU systemweit, Median |
| --- | ---: | ---: | ---: |
| Vor Aufnahme | 0,12 % | – | 17 % |
| 10 Hz | 0,69 % | 54 / 98 ms | 29 % |
| 30 Hz | 1,69 % | 16 / 30 ms | 25 % |
| Nach Aufnahme | 0,11 % | – | 24 % |

Die Alterswerte umfassen pro Rate 45 Stichproben über die drei Fenster.
Bei 10 Hz erhielt jedes Fenster 28 neue Bilder, bei 30 Hz jeweils 82–83.
Die systemweite GPU-Auslastung (`Device Utilization %` aus IOAccelerator)
schwankte bereits ohne Aufnahme. Der Anteil der Streams lässt sich aus
diesem kurzen Lauf nicht isolieren.

### Kürzerer Vorlauf

`--stream` reserviert jetzt ein Bildintervall anhand der maximalen
Displayfrequenz, auf Monitor 3 also 16,67 ms bei 60 Hz. Bei unbekannter
Frequenz bleiben 33 ms. `--snapshot` und `--live` behalten ihren Vorlauf.
Vor dem ersten AX-Auftrag jeder Phase prüft der Prototyp ab dem geplanten
Start, ob AppKit das Panel als sichtbar meldet und alle drei Präsentationslayer
verfügbar sind. Andernfalls wartet er auf den nächsten Tick und bricht bei
Erreichen des Animationsendes ab.

Je ein weiterer Lauf mit denselben drei Fenstern. Die Streams waren nach
525 bzw. 377 ms bereit. Dieser einmalige Aufwand bleibt separat.

| Dauer | Bewegung | Geplanter Vorlauf vorher → jetzt | Bereit nach geplantem Start | Übergabe nach Ende | Gesamt vorher → jetzt |
| ---: | --- | ---: | ---: | ---: | ---: |
| 180 ms | Anordnen | 55,5 → 37,9 ms | 9,1 ms | 106,1 ms | 304 → 324 ms |
| 180 ms | Verschieben | 35,4 → 19,1 ms | 3,6 ms | 6,9 ms | 224 → 206 ms |
| 180 ms | Breite ändern | 35,3 → 19,5 ms | 9,5 ms | 28,6 ms | 255 → 228 ms |
| 500 ms | Anordnen | 51,3 → 33,3 ms | 5,9 ms | 16,9 ms | 569 → 550 ms |
| 500 ms | Verschieben | 37,2 → 18,9 ms | 3,3 ms | 9,8 ms | 544 → 529 ms |
| 500 ms | Breite ändern | 38,9 → 18,9 ms | 4,1 ms | 14,0 ms | 552 → 533 ms |

Die Gesamtzeit reicht von der Vorbereitung bis zum Ausblenden des Panels.
`ready_after_start_ms` liegt innerhalb der Animation. In allen sechs Phasen
war das Panel beim ersten geprüften Tick bereit (`deferred_ticks=0`). Nach Rückkehr
von `CATransaction.flush()` blieben 14,2–16,2 ms bis zum geplanten Start
(`flush_margin_ms`). Das belegt weder den ersten sichtbaren Bildwechsel
noch einen flackerfreien Übergang.

Beim Anordnen mit 180 ms dauerte der AX-Auftrag für vzctl 214 ms und endete
44 ms nach dem geplanten Ende. Bis zum Ausblenden vergingen weitere 63 ms.
Der frühere Start verkürzte hier die Gesamtzeit nicht. Die Einzelmessungen
erlauben keine Aussage über die Ursache der Schwankung. In beiden Läufen
stimmten alle Ziel- und Ausgangsrahmen exakt. Es gab keine AX-Timeouts.

### Übergabe pro Fenster

Im aktuellen Versuch können `--stream` und `--snapshot` die Vorschau pro
Fenster freigeben. Bei laufenden Streams prüft der Prototyp die Sichtbarkeit
des Panels bereits im Vorlauf. Der erste geeignete Display-Link-Tick löst die
AX-Aufträge aus. `ready_offset_ms` kann daher negativ sein. Die Dauer und die
Kurve der Animation bleiben gleich.

1. Ein einmaliger Dispatch-Timer mit `.strict` stößt die Prüfung zum
   geplanten Ende an. Eine spätere AX-Rückmeldung löst sie direkt erneut aus.
2. Für fertige Fenster mit passender Geometrie bekommt das Panel transparente
   Ausschnitte. Wenn ein Rahmen fehlt, gibt es keine Teilfreigabe. Der Bereich
   zwischen aktueller und geplanter Position eines anderen Fensters darf das
   freizugebende Ziel nicht schneiden.
3. Solange AX-Aufträge laufen, wartet der Prototyp auf Rückmeldungen. Sind alle
   zurückgekehrt, aber die Rahmen stimmen noch nicht, prüft er nach jeweils
   4 ms erneut. Nach 750 ms ohne Erfolg bricht er ab und stellt die Fenster
   zurück. Sobald alle Ziele stimmen, verschwindet das ganze Panel.

Die erste Variante mit `asyncAfter` lag beim Verschieben in 500 ms trotz
sofort passender Rahmen 26 ms hinter dem geplanten Ende. Mit präziserem
Timer, aber gemeinsamer Übergabe blieb beim Anordnen in 180 ms das gesamte
Panel noch 114 ms stehen. Nur vzctl meldete bei der ersten Prüfung einen
abweichenden Rahmen. Bei der ersten Teilfreigabe waren Teams und Grok Bot nach
4 ms frei, vzctl nach 171 ms. Der Prototyp prüfte dabei 19-mal nach, auch
während des laufenden AX-Auftrags.

**Letzte Messung mit Rückmeldungen.** Wieder je ein SCStream-Lauf auf Monitor 3.
Alle Zeiten ab geplantem Animationsende. Als Vergleich dient der Versuch mit
kürzerem Vorlauf und gemeinsamer Übergabe beim nächsten Display-Link-Tick.

| Dauer | Bewegung | Vorher alle | Jetzt Teams und Grok Bot | Jetzt vzctl | Nachprüfungen |
| ---: | --- | ---: | ---: | ---: | ---: |
| 180 ms | Anordnen | 106,06 ms | 0,70 ms | 123,88 ms | 8 |
| 180 ms | Verschieben | 6,86 ms | 2,54 ms | 2,54 ms | 0 |
| 180 ms | Breite ändern | 28,62 ms | 2,38 ms | 15,81 ms | 1 |
| 500 ms | Anordnen | 16,91 ms | 4,21 ms | 4,21 ms | 0 |
| 500 ms | Verschieben | 9,76 ms | 1,54 ms | 1,54 ms | 0 |
| 500 ms | Breite ändern | 13,98 ms | 8,45 ms | 8,45 ms | 0 |

Beim kurzen Anordnen dauerte der AX-Auftrag für vzctl 241 ms. Er kehrte
63 ms nach Animationsende zurück. Bis zur vollständigen Freigabe vergingen
weitere 61 ms. Die Trennung verkürzt die Wartezeit der anderen Fenster.
Wie schnell eine einzelne App reagiert, schwankte zwischen den Läufen.
Alle Ziel- und Ausgangsrahmen stimmten exakt, ohne AX-Timeouts.

`partial_late_ms` endet nach dem Einreichen der Maske bei Core Animation,
`reveal_late_ms` nach dem Ausblenden des Panels. `geometry_ms` misst die
letzte Rahmenprüfung, `hide_ms` das Ausblenden und Freigeben des Panels.
Das misst weder den tatsächlichen Bildwechsel noch die Aktualität des
Fensterinhalts. Die Bedienbarkeit der transparenten Ausschnitte wurde nicht
getestet.

### Vergleich von 250 und 300 ms

Vier Läufe mit demselben Release-Build und `--stream` auf Monitor 3
(60 Hz, vzctl, Teams und Grok Bot). Reihenfolge 250, 300, 300, 250 ms.
Die Kurve, der Vorlauf von einem Bildintervall und die getrennte Freigabe
blieben unverändert. Zwischen den Läufen wurden die Ausgangsrahmen geprüft.

| Dauer und Lauf | Anordnen bis Teams und Grok Bot frei | Anordnen bis vzctl frei | Verschieben bis alle frei | Breite ändern bis alle frei |
| --- | ---: | ---: | ---: | ---: |
| 250 ms · 1 | 1,04 ms | 81,07 ms | 1,02 ms | 1,61 ms |
| 250 ms · 2 | 8,47 ms | 77,36 ms | 1,92 ms | 0,93 ms |
| 300 ms · 1 | 13,54 ms | 13,54 ms | 3,60 ms | 4,73 ms |
| 300 ms · 2 | 8,78 ms | 8,78 ms | 0,73 ms | 3,11 ms |

Die Tabelle zeigt die Zeit **ab geplantem Animationsende**. Beim Anordnen
mit 250 ms wich der Rahmen von vzctl bei der ersten Prüfung jeweils noch um
45 Punkte ab. Der Prototyp prüfte acht bzw. fünf Mal nach. Mit 300 ms stimmten
alle Rahmen beim ersten Versuch. Davon entfielen 13,26 bzw. 8,47 ms auf die
Abfrage der Geometrie. Beim Verschieben und Ändern der Breite war bei keiner
der beiden Dauern eine Nachprüfung nötig.

Vom geplanten Start bis zur vollständigen Freigabe dauerte das Anordnen bei
250 ms rund 327–331 ms, bei 300 ms rund 309–314 ms. Einschließlich der
Vorbereitung mit laufenden Streams waren es 362–370 bzw. 344–346 ms.
Die AX-Aufträge für vzctl schwankten beim Anordnen zwischen 85 und 244 ms.
Zwei Läufe pro Dauer liefern einen Anhaltspunkt für diese Apps. Sie belegen
keine allgemeine Mindestdauer und messen keinen sichtbaren Bildwechsel.
Alle vier Läufe erreichten die Ziele und die ursprünglichen Fensterrahmen
exakt, ohne AX-Timeouts.
