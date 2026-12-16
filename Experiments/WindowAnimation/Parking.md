# Fenster inaktiver Workspaces parken

Wie weit lässt sich ein fremdes Fenster per Accessibility aus dem sichtbaren
Bereich schieben? Der Versuch startet eine zweite Kopie des
[Prototyps](README.md) mit einem einzigen AppKit-Fenster. Nur dieses Fenster
wird bewegt. Der aufrufende Prozess benötigt Zugriff auf die Bedienungshilfen.

```sh
cd Experiments/WindowAnimation
swift run -c release WindowAnimation --park
```

## Ablauf

Der Versuch setzt die obere gegenüberliegende Fensterecke an die untere linke
oder rechte Ecke jedes Displays. Die geplante Überlappung beträgt auf beiden
Achsen jeweils 0, 0,5 oder 1 Punkt. Ziele mit Fläche auf einem anderen Display
werden übersprungen. Eine gemeinsame Kante allein zählt als leere Fläche.

Nach 150 ms liest der Versuch die Fenstergeometrie über AX zurück.
`overlap_pt` enthält Breite und Höhe der Schnittfläche für jedes Display in
AppKit-Reihenfolge. `frontmost_unchanged` vergleicht die vorderste App zu diesem
Zeitpunkt mit der vor dem Start des Hilfsprozesses. Nach jedem Versuch geht das
Fenster zurück an seine Ausgangsposition. Nach weiteren 150 ms wird der gesamte
Rahmen geprüft. Bei über einem Punkt Abweichung bricht der Versuch ab.

## Messung mit drei Monitoren

macOS 26.6.2, Apple Silicon, SIP aktiv, Release-Build. Das Testfenster maß
472 × 272 Punkte. Links stand ein Retina-Display (2056 × 1329 Punkte, bis
120 Hz), in der Mitte der Hauptmonitor (3840 × 1600, 60 Hz), rechts ein
Hochformatmonitor (1440 × 2560, 60 Hz). Die beiden linken Unterkanten waren
bündig, die rechte lag 432 Punkte tiefer.

Zwei vollständige Läufe mit jeweils elf Positionen ergaben identische Werte.

- **0 Punkte.** An der Grenze der bündigen Displays ragte das Fenster je nach
  Ziel mit 472 × 32 oder 432 × 99 Punkten auf den Nachbarmonitor. An den drei
  übrigen getesteten Ecken blieben jeweils 40 × 32 Punkte auf dem Zieldisplay.
- **0,5 Punkte.** Links außen und unten links am Hochformatmonitor blieben
  40 × 32 Punkte, unten rechts am Hochformatmonitor 1 × 32 Punkte.
- **1 Punkt.** An allen drei freien Ecken blieben 1 × 32 Punkte auf dem
  Zieldisplay. Am mittleren Display schieden beide unteren Ecken bereits
  wegen der Nachbarmonitore aus.

Alle 22 Rücksetzungen hatten eine Abweichung von 0 Punkten. Die vorderste
App war bei jeder Stichprobe dieselbe. Das prüft weder den Fokus einzelner
Fenster noch kurze Fokuswechsel zwischen den Messzeitpunkten.

## Konsequenzen für Workspaces

Ein rechnerisch freier Platz reicht nicht aus. macOS kann den Rahmen
verschieben. Für einen weiteren Test mit fremden Apps sollten wir eine freie
Ecke über alle Displays suchen, die tatsächlichen Überschneidungen prüfen und
bei einem unerwarteten Ergebnis das Fenster sofort zurückholen.

Die Messung betrifft Rahmengeometrie. Der [Overlay-Versuch](ParkingOverlay.md)
prüft ergänzend, welche Pixel sichtbar bleiben und wie sich der Hintergrund
an der Parkposition aktualisieren lässt. Ob andere Apps das gleiche
Verhalten zeigen und wie Fenster nach einem [Absturz](../../Docs/Persistence.md)
wieder erreichbar werden, ist noch offen.
