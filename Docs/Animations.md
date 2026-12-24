# Animationen unter macOS

[Übersicht](../README.md) · [Fenstersynchronisation](Synchronization.md) · [IPC](Control.md)

[HyprMac](GettingStarted.md) bewegt Fenster über Accessibility (AX).
Für einzelne Apps kann eine SCStream-Vorschau die Bewegung darstellen,
während AX das echte Fenster am Ziel platziert. Der
[Systemintegritätsschutz (SIP)](GettingStarted.md#systemschutz-und-berechtigungen)
bleibt vollständig aktiviert. Jede Bewegung lässt sich unterbrechen. Ihre
Geschwindigkeit hängt auch von der Zielanwendung ab.

## Animationsdauer

| Animation | Standarddauer |
| --- | ---: |
| Layoutänderung | 300 ms |
| Reines Verschieben | 180 ms |
| Reine Größenänderung | 250 ms |

Die Dauer beschreibt die geplante Interpolation. Die drei Werte lassen sich
über die [Lua-Konfiguration](Control.md#lua-und-live-reload) einzeln anpassen. Bei
[manueller Maussteuerung](Synchronization.md#entscheidungsfolge-pro-fenster)
folgt das Fenster unmittelbar der Eingabe.

Einige Apps melden über `AXEnhancedUserInterface` einen Modus mit eigenen
Animationen. Dann kann AX bereits das Ziel zurückgeben, während der
WindowServer noch einen Zwischenstand zeigt. Unmittelbar aufeinanderfolgende
Änderungen an Größe und Position können einander überschreiben.
HyprMac verkleinert solche Fenster zuerst, verschiebt sie anschließend
und vergrößert sie bei Bedarf am Ziel. Zwischen den Schritten prüft es
begrenzt die sichtbaren Rahmen im WindowServer. Die App-Einstellung bleibt
unverändert. Dauer und Kurve dieser Schritte bestimmt macOS.

Die 300 ms für Layoutänderungen stammen aus dem
[Vergleich mit 250 ms](../Experiments/WindowAnimation/LiveTest.md#vergleich-von-250-und-300-ms).
Bei 250 ms hinkte eine von drei Apps dem Ende der Animation hinterher. Neu
erkannte Mindestgrößen korrigiert HyprMac ohne weitere Animation. Die erste
Ermittlung der Grenzen [verlängert den Wechsel](ThreeDisplayTest.md#zeit-bis-zum-stabilen-layout) dennoch.

## SCStream für ausgewählte Apps

Die [Auswahl pro App](GettingStarted.md#scstream-pro-app) ist anfangs leer.
Für passende Fenster auf sichtbaren Workspaces prüft HyprMac die Freigabe
zur Bildschirmaufnahme. Der [Fensterfilter](https://developer.apple.com/documentation/screencapturekit/sccontentfilter)
bezieht sich auf ein einzelnes Fenster. Fensternummer, Prozess und Bundle-ID
müssen übereinstimmen. Cursor, Schatten, Kindfenster, Audio und Mikrofon
sind ausgenommen. Die Quelle liefert höchstens 30 Bilder pro Sekunde mit
einer [Puffertiefe](https://developer.apple.com/documentation/screencapturekit/scstreamconfiguration/queuedepth)
von drei. HyprMac behält das jeweils letzte verfügbare Bild. Bei einer
unterbrochenen Quelle verwirft es dieses Bild und beendet die Vorschau.

1. Pro beteiligtem Monitor hält HyprMac ein leeres, nicht aktivierendes
   Panel bereit. Bei einem Layoutwechsel liest es die Fensterreihenfolge.
   Start und Ziel müssen vollständig auf derselben Arbeitsfläche liegen.
   Überdeckt ein anderes normales Fenster die Startfläche, bleibt es für
   diese Kachel bei AX. Kleine Bedienflächen derselben App innerhalb der
   Titelleiste dürfen sichtbar sein.
2. Core Animation interpoliert Position und Größe eines Standbilds mit der
   konfigurierten Bézier-Kurve. Die Bildrate der Quelle gibt dabei keinen
   Animationstakt vor. Alle Kacheln einer Änderung teilen sich einen Start
   mit einem Bildintervall Vorlauf auf dem langsamsten beteiligten Display.
   Bei unbekannter Bildfrequenz beträgt der Vorlauf 33 ms.
3. Das Panel lässt Mausklicks durch. Schwarze Flächen unter dem Bild decken
   den aktuellen und den gewünschten Fensterrahmen ab. Ohne verwendbares
   Bild oder bei ausbleibender Panel-Anzeige bewegt HyprMac das Fenster
   direkt per AX. Es prüft die Anzeige im Bildtakt bis zu 75 ms nach dem
   geplanten Start. Meldet AppKit das Panel dann noch als verdeckt, kann
   der WindowServer die unverdeckte Fläche bestätigen. Nach Animationsende
   beginnt keine Vorschau mehr.
4. Hinter dem Bild platziert AX das echte Fenster ohne eigene Interpolation.
   Bei Bedarf verkleinert HyprMac es vor dem Verschieben und vergrößert
   es erst am Ziel. So kann macOS die neue Größe am alten Ort nicht am
   Bildschirmrand beschneiden. Eine neue Bewegung setzt an der sichtbaren
   Position des Layers an. Ein manueller Drag beendet die Vorschau.
5. Ab Animationsende gibt HyprMac jede Kachel einzeln frei. AX und
   WindowServer müssen die Zielgeometrie bis auf einen Punkt bestätigen.
   Die Wege anderer Vorschaufenster auf dem Panel müssen die Kachel
   freilassen. Bei ausstehender Bestätigung wird die Vorschau spätestens
   bei der ersten Prüfung 750 ms nach dem geplanten Ende entfernt.

Bei einer abgelehnten Platzierung entfällt die Vorschau sofort. Das normale
[Lernen von Mindestgrößen](Synchronization.md) bleibt aktiv. Floating-Fenster,
minimierte Fenster und inaktive Workspaces erhalten keine Streams. Sind alle
drei Animationsdauern null, baut HyprMac die Quellen ab.
Beim Wechsel des nativen macOS-Space oder der Monitoranordnung verwirft
HyprMac die Vorschauen, Panels und Quellen vor der nächsten Fenstererfassung.

Der [Systemtest auf drei Monitoren](ThreeDisplayTest.md#scstream-mit-separaten-testfenstern)
prüft sechs Fenster, die Übergaben und den Abbau der Panels.

## Bewegung per Accessibility

Bei direkter Animation berechnet HyprMac die aktuelle Geometrie aus der
verstrichenen Zeit. Hinkt eine App hinterher, zählt das neueste Zwischenziel.
Pro Fenster läuft höchstens ein Auftrag, damit eine langsame App
[die anderen nicht blockiert](../Experiments/WindowAnimation/LiveTest.md#beobachtung-auf-monitor-3).

## Warum HyprMac so arbeitet

- **Minimieren statt Parken.** Am Bildschirmrand geparkte Fenster lassen
  [sichtbare Reste](../Experiments/WindowAnimation/Parking.md), auch auf
  Nachbarmonitoren. [AeroSpace](https://nikitabobko.github.io/AeroSpace/guide#emulation-of-virtual-workspaces)
  dokumentiert dasselbe. Eine [Maske](../Experiments/WindowAnimation/ParkingOverlay.md)
  kann den Rest verdecken, belastet aber [dauerhaft die GPU](../Experiments/WindowAnimation/ParkingStream.md).
  Die [adaptive Maske](../Experiments/WindowAnimation/AdaptiveParking.md) spart
  Last im Stillstand, zeigt das erste geänderte Bild aber erst nach 86 bis
  210 ms. Sie bleibt ein Experiment.
- **Keine privaten Aufrufe zum Bewegen.** Im [SkyLight-Versuch](../Experiments/WindowAnimation/SkyLight.md)
  mit aktivem SIP blieb ein fremdes Fenster bei allen neun Varianten sichtbar
  und an derselben Stelle. Ein [anderer Test](https://github.com/OmniNull/OmniWM/issues/870)
  kommt zum selben Ergebnis.
- **Laufende Streams statt einzelner Aufnahmen.** Eine Aufnahme bei Bedarf
  kostete [119 bis 176 ms](../Experiments/WindowAnimation/LiveTest.md#snapshot-test).
  Laufende Streams liefern das Bild sofort. Wie viel viele Streams zugleich
  kosten, ist noch nicht gemessen.
- **Jede Kachel einzeln freigeben.** So wartet ein fertiges Fenster
  [nicht auf ein langsames](../Experiments/WindowAnimation/LiveTest.md#übergabe-pro-fenster),
  sobald sich kein anderes mehr über seine Fläche bewegt.

## Geplant

HyprBrowser und HyprTerm sollen ihre Bewegung selbst zeichnen und Fenster
inaktiver Workspaces ausblenden, statt sie zu minimieren. HyprMac übergibt
ihnen dafür Ziel, Dauer, Kurve und einen gemeinsamen Startzeitpunkt per IPC.
Heute bewegt HyprMac sie wie alle anderen Apps über Accessibility.
