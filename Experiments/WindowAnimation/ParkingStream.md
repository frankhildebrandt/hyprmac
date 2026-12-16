# Bewegter Hintergrund unter einem geparkten Fenster

```sh
cd Experiments/WindowAnimation
swift run -c release WindowAnimation --park-stream
```

Der Versuch erweitert den [statischen Overlay-Test](ParkingOverlay.md). Er
benötigt Bildschirmaufnahme und Bedienungshilfen. Je freier Ecke laufen ein
eigener Hilfsprozess und ein SCStream. Die Ecken werden nacheinander getestet.
Die Aufnahmen der 96 × 96 Punkte großen Testfläche bleiben im Speicher.

## Ablauf

1. Einen 1 × 32 Punkte großen Fensterrest verdecken. Schwarze Streifen auf
   Weiß laufen mit 60 Punkten pro Sekunde nach unten. Bei gleicher Bewegung
   zunächst ohne laufenden Stream messen (`baseline`).
2. Den Ausschnitt mit bis zu 60 Bildern pro Sekunde aufnehmen. Der Filter
   schließt das Overlay und das geparkte Fenster aus. Nur bei Änderungen
   innerhalb der Maske ein Bild an Core Animation übergeben (`moving`).
3. Bewegung stoppen, 300 ms warten und den Stream weiterlaufen lassen
   (`still`). Die Ecke mit der ursprünglichen Testfläche vergleichen (`settled`).
4. Bewegung erneut starten. Zwölf Kontrollaufnahmen vergleichen die Position
   der Streifenkante im äußersten Pixel mit der Position acht Punkte weiter
   innen. Die Lastmessung ist vor diesen Aufnahmen abgeschlossen.

`lag_px` gibt den Versatz in physischen Pixeln an. Ein Pixel entspricht bei
dieser Geschwindigkeit rund 16,7 ms auf dem 1×-Display und 8,3 ms bei 2×.
Die Streifen wiederholen sich alle 32 Punkte. Längere Aussetzer können sich
hinter einem ganzen Vielfachen dieser Periode verbergen. Mehrdeutige Kanten
werden verworfen. Die Aufnahmen zeigen das zusammengesetzte Bild und erlauben
keine Aussage über die exakte Ausgabezeit des Panels. `age_p95_ms` erfasst
die Differenz zwischen Aktualisierung des Layers und Zeitstempel im Stream.

## Rückkopplung

Im ersten Versuch aktualisierte jedes gelieferte Bild das Overlay. Trotz
stehendem Hintergrund kamen in rund einer Sekunde 56 bis 59 weitere Bilder
an. In einem Kontrolllauf blieben sie aus, sobald der Empfänger keine neuen
Bilder mehr an das Panel übergab. Der Prototyp vergleicht deshalb vor der
Bildkonvertierung nur die verdeckten 32 bzw. 128 BGRA-Pixel.

## Messwerte

Zwei vollständige Release-Läufe auf macOS 26.6.2 (25G83), Apple Silicon,
SIP aktiv, drei Displays. Getestet wurden die linke untere Ecke des
Retina-Displays (2×) und beide unteren Ecken des Hochformatmonitors (1×).

- Nach 142 bis 187 ms war das erste Bild verfügbar. Während der Bewegung
  aktualisierte sich das Overlay 56,0 bis 57,2 Mal pro Sekunde.
- In den sechs Ruhephasen von je rund 1,5 s wurden keine neuen vollständigen
  Bilder verarbeitet. Sobald die Bewegung wieder begann, folgte das Overlay
  ohne Neustart. Alle sechs Fenster kehrten exakt an ihre Ausgangsposition zurück.
- Von 72 auswertbaren Stichproben zeigten 21 keinen messbaren Versatz,
  16 einen halben Punkt und 35 einen Punkt. Das entspricht bei dieser
  Bewegung bis zu rund 17 ms. In einem Vorversuch traten auch zwei Punkte
  Versatz auf. Die beobachteten Werte sind keine garantierte Obergrenze.
- Im Stand stimmten auf dem 1×-Monitor alle Pixel mit der Referenz überein.
  Auf dem Retina-Display wichen 28 Pixel um höchstens zwei von 255 Stufen
  je Farbkanal ab. Das Anfordern des Referenzfarbraums änderte den Befund
  im Vergleich zum Vorversuch nicht.

### Ressourcen

Die Bereiche umfassen sechs Messungen je Phase. Die CPU-Angabe bezieht sich
auf einen Kern. Der Speicherwert ist der physische Footprint am Phasenende.
Beides betrifft nur den Prototypprozess. Die GPU-Spalte enthält die mittlere
Geräteauslastung je Phase aus IOAccelerator, abgefragt alle 200 ms.

| Phase | CPU des Prototyps | Speicher | GPU systemweit |
| --- | ---: | ---: | ---: |
| Bewegung ohne Stream | 0,09–0,18 % | 11,3–12,8 MiB | 2,7–13,5 % |
| Bewegung mit Stream | 1,31–2,15 % | 11,5–12,9 MiB | 30,9–40,1 % |
| Stillstand mit Stream | 0,09–0,20 % | 11,5–12,8 MiB | 22,3–31,1 % |

Der prozessbezogene GPU-Zähler lieferte durchgehend eine Differenz von null.
Die Gerätewerte enthalten auch den WindowServer und andere Anwendungen.
Die kurzen Messungen erlauben keine Zuordnung des GPU-Anteils zu HyprMac
oder eine Aussage über den Energieverbrauch im Dauerbetrieb. Vor einer
Entscheidung über dauerhaft aktive Streams sollten wir eine längere Ruhephase
mit und ohne Stream bei identischem ruhendem Hintergrund vergleichen.
Der [adaptive Versuch](AdaptiveParking.md) untersucht diesen Vergleich.
