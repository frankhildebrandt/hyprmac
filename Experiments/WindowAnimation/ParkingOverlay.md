# Fensterrest mit einem Overlay verdecken

Der [Parkversuch](Parking.md) ließ an den freien Ecken jeweils 1 × 32 Punkte
des Fensterrahmens auf dem Bildschirm. Kann HyprMac die sichtbaren Pixel
durch den eigentlich dahinterliegenden Bildinhalt ersetzen?

## Ausführen

```sh
cd Experiments/WindowAnimation
swift run -c release WindowAnimation --park-overlay
```

Der Versuch benötigt Zugriff auf Bedienungshilfen und Bildschirmaufnahme.
Er bewegt nur das Fenster eines eigenen Hilfsprozesses. Die Testflächen in
den unteren Monitorecken während der Messung frei halten. Die Aufnahmen
bleiben im Speicher. Die Ausgabe enthält nur Messwerte.

## Messaufbau

Pro freier Ecke liegt eine weiße Fläche mit einem orangefarbenen Streifen
hinter dem Testfenster. ScreenCaptureKit erfasst die Ecke mit 96 × 96 Punkten
in der Auflösung des jeweiligen Displays. Die Bildvergleiche zählen jeden
Pixel, bei dem sich mindestens ein 8-Bit-sRGB-Kanal unterscheidet
(`changed_px`). `peak` ist die größte absolute Kanalabweichung.

1. Den Hintergrund aufnehmen. Das Hilfsfenster mit einem Punkt Überstand
   parken und den tatsächlichen Rahmen über Accessibility zurücklesen.
   Bei einer Überschneidung mit einem weiteren Monitor abbrechen.
2. Den Ausschnitt ohne Overlay mit dem ursprünglichen Hintergrund vergleichen
   (`parked`). Dann zeigt ein nicht aktivierendes, mausdurchlässiges Panel
   das ursprüngliche Bild. Eine Maske begrenzt es erst auf den Fensterrest
   mit 32 Punkten Zugabe für Schatten (`padded`), dann auf den Rest allein
   (`frame_only`).
3. Den weißen Hintergrund auf Blau umstellen. Den alten Bildausschnitt
   stehen lassen (`stale`). Für die Aktualisierung schließt ein Aufnahmefilter
   das geparkte Fenster und das Panel aus. Das neue Bild in derselben schmalen
   Maske anzeigen (`refreshed`).
4. Das Overlay entfernen und das Fenster geparkt lassen (`uncovered`).
   Danach das Fenster zurückholen und seinen Rahmen prüfen. Die jetzt freie
   Ecke ist die unabhängige Referenz für alle drei Aufnahmen auf Blau.

Vor jeder Kontrollaufnahme wartet der Versuch 150 ms. Die Aktualisierung
selbst startet ohne diese Wartezeit. `capture_ms` umfasst die Ermittlung
der Fenster, den Filteraufbau und die Aufnahme bis zum fertigen Bild.
Der Zeitpunkt der Darstellung auf dem Monitor wird nicht gemessen.

## Zwei Release-Läufe

macOS 26.6.2 (25G83), Apple Silicon, SIP aktiv. Derselbe Aufbau mit drei
Monitoren wie im Parkversuch. Beide Läufe ergaben dieselben Pixelzahlen.

| Abweichende Pixel | Retina links unten (2×) | Hochformat links unten (1×) | Hochformat rechts unten (1×) |
| --- | ---: | ---: | ---: |
| Geparkt, weißer Hintergrund | 80 | 21 | 21 |
| Maske mit Zugabe | 0 | 0 | 0 |
| Maske nur über 1 × 32 Punkten | 0 | 0 | 0 |
| Alter Ausschnitt auf Blau | 100 | 25 | 25 |
| Aktualisierter Ausschnitt auf Blau | 0 | 0 | 0 |
| Overlay entfernt, weiterhin geparkt | 80 | 21 | 21 |

Die sechs gefilterten Aufnahmen dauerten 44,24 bis 50,51 ms. Das Fenster
blieb beim Aktualisieren an seiner Parkposition. Alle sechs Rücksetzungen
hatten eine Abweichung von 0 Punkten.

## Einordnung

Bei diesem AppKit-Fenster reichte die kleine Maske aus. Auch außerhalb des
Rahmens blieb im Messbereich keine Abweichung. Bei wechselndem Inhalt muss
HyprMac den Ausschnitt aktualisieren. Die Einzelaufnahme belegt, dass sich
der Hintergrund rekonstruieren lässt. Für laufende Änderungen sind noch
Verzögerung, Ressourcenbedarf und mögliche Übergangsartefakte zu prüfen.

Das Overlay ändert nur die Darstellung. Der Hilfsprozess ignoriert selbst
Mausereignisse. Klicks, Fokus, andere Fensterarten und die Wiederherstellung
nach einem Absturz sind deshalb weiterhin separat zu testen.
