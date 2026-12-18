# Animationen unter macOS

[Übersicht](../README.md) · [Fenstersynchronisation](Synchronization.md) · [IPC](Control.md)

Die [Basisversion](GettingStarted.md) bewegt Fenster über Accessibility (AX).
Für einzelne Apps kann eine SCStream-Vorschau die Bewegung darstellen,
während AX das echte Fenster am Ziel platziert.

Der [Systemintegritätsschutz (SIP)](GettingStarted.md#systemschutz-und-berechtigungen) bleibt vollständig
aktiviert. Ziel sind unterbrechbare Bewegungen und
Größenänderungen mit konfigurierbaren Bézier-Kurven. Die Geschwindigkeit
hängt auch von der Zielanwendung ab. Native macOS-Fensterrahmen genügen
für die erste Version. Eigene Gradient-Borders haben geringere Priorität.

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

Im [Live-Test mit drei Monitoren](ThreeDisplayTest.md) brauchten vier
Fenster beim erneuten Wechsel zu Master 586 ms bis zum stabilen Layout.
Neu erkannte Mindestgrößen korrigiert HyprMac ohne zusätzliche eigene
Animation. Die erste Ermittlung der Grenzen verlängert den Wechsel dennoch.

Im [Vergleich von 250 und 300 ms](../Experiments/WindowAnimation/LiveTest.md#vergleich-von-250-und-300-ms)
erreichten Teams, Grok Bot und vzctl bei 300 ms in beiden Läufen ihre Ziele
bis zur ersten Prüfung. Bei 250 ms gab der Prototyp das Fenster von vzctl
erst 77 bis 81 ms nach Animationsende frei.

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

## Zwei Wege zum selben Layoutziel

**HyprBrowser 0.1** erhält seine Geometrie wie andere Apps über Accessibility.
Für **HyprBrowser und das geplante [HyprTerm](HyprTerm.md)** ist eine direkte Übergabe
vorgesehen. HyprMac soll Ziel, Dauer, Kurve, Revision und einen gemeinsamen
monotonen Startzeitpunkt per IPC übermitteln.
Die Apps berechnen ihre Zwischenbilder lokal. Ein neuer Auftrag setzt die
Bewegung an der aktuellen Position fort. Ob dabei der Inhalt flüssig mitwächst,
müssen wir für Terminal und Webseiten separat messen.

Eigene Apps können Fenster inaktiver Workspaces mit
[`NSWindow.orderOut`](https://developer.apple.com/documentation/appkit/nswindow/orderout%28_%3A%29)
ausblenden und offen halten. Die Apps müssen die Fenster auch nach einem
[Verbindungsabbruch](Persistence.md) wieder zugänglich machen können.

**Fremde Fenster** erhalten Positions- und Größenänderungen per Accessibility.
Bei direkter Animation berechnet HyprMac die aktuelle Geometrie aus der
verstrichenen Zeit. Hinkt eine App hinterher, zählt das neueste Zwischenziel.
Die App stellt alte Zwischenbilder nicht in eine Warteschlange.

## Experimente zum Parken von Fenstern

Die Basisversion minimiert Fenster inaktiver Workspaces. Die folgenden
Versuche zur Verdeckung von Randflächen sind vom Layoutübergang unabhängig.

Für inaktive fremde Fenster prüfen wir das Parken am Bildschirmrand.
[AeroSpace](https://nikitabobko.github.io/AeroSpace/guide#emulation-of-virtual-workspaces)
dokumentiert sichtbare Restkanten und Einschränkungen bei bestimmten
Monitoranordnungen. Gerade bei benachbarten Displays darf ein Übergang keine
fremden Fenster unbeabsichtigt auf dem zweiten Display zeigen.

Im [Parkversuch mit drei Monitoren](../Experiments/WindowAnimation/Parking.md)
ragte das Testfenster in einem Fall 432 × 99 Punkte auf den Nachbarmonitor,
obwohl das Ziel außerhalb lag. Bei einem Punkt geplanter Überlappung
blieben an den drei freien Ecken jeweils 1 × 32 Punkte des Fensterrahmens
auf dem Zieldisplay. Die tatsächliche Geometrie muss nach dem Verschieben
auf allen Monitoren geprüft werden.

Im [Overlay-Versuch](../Experiments/WindowAnimation/ParkingOverlay.md) genügte
eine Maske über dem 1 × 32 Punkte großen Rest. Nach einem Hintergrundwechsel
rekonstruierte ScreenCaptureKit den Ausschnitt unter Ausschluss des geparkten
Fensters und des Overlays. An den drei getesteten Ecken stimmten anschließend
alle gemessenen Pixel mit der freien Ecke überein.

Mit [laufendem SCStream](../Experiments/WindowAnimation/ParkingStream.md)
folgte die Maske bewegten Streifen in zwei Messläufen mit bis zu einem Punkt
Versatz. Ein Vergleich der verdeckten Pixel verhinderte fortlaufende
Aktualisierungen im Stillstand. Die systemweite GPU-Last blieb erhöht.
Vor einem Dauereinsatz sind längere Vergleichsmessungen und Tests mit
Mauseingaben nötig. Beim [adaptiven Versuch](../Experiments/WindowAnimation/AdaptiveParking.md)
sank die systemweite GPU-Last im Stillstand. Das erste geänderte Bild kam
nach 86–210 ms, im Dauerbetrieb nach 11–36 ms. Die adaptive Maske bleibt
deshalb vorerst ein Experiment.

## Grenzen und Alternativen

- Private APIs kommen gezielt für Fensteridentifikation und Ereignisse infrage.
  Ein [Vergleichstest zu SkyLight](https://github.com/OmniNull/OmniWM/issues/870)
  meldet unter macOS 27.2 erfolgreiche Aufrufe ohne sichtbare Wirkung auf
  fremde Fenster. In unserem [SkyLight-Versuch](../Experiments/WindowAnimation/SkyLight.md)
  unter macOS 26.6.2 mit aktivem SIP blieb das Fenster eines zweiten Prozesses
  bei allen neun Varianten sichtbar und an derselben Position. Diese Aufrufe
  sind für uns daher keine verlässliche Grundlage für Workspace-Wechsel.
- Animierte Abbilder über [ScreenCaptureKit](https://developer.apple.com/documentation/screencapturekit)
  benötigen Zugriff auf die Bildschirmaufnahme. Im
  [Snapshot-Test](../Experiments/WindowAnimation/LiveTest.md#snapshot-test)
  bewegten sich die drei Abbilder unabhängig von der Dauer der AX-Aufträge.
  Die Aufnahme bei Bedarf kostete allein 119 bis 176 ms. Im
  [SCStream-Test](../Experiments/WindowAnimation/LiveTest.md#scstream-test)
  brauchten drei Streams einmalig rund 390 ms bis zu den ersten Bildern.
  Mit [einem Bildintervall für das Panel](../Experiments/WindowAnimation/LiveTest.md#kürzerer-vorlauf)
  lag der geplante Vorlauf bei laufenden Streams auf dem 60-Hz-Monitor
  bei 19 bis 38 ms. Bei der [Übergabe pro Fenster](../Experiments/WindowAnimation/LiveTest.md#übergabe-pro-fenster)
  gibt eine Maske fertige, nicht überlappende Fenster einzeln frei. So konnten
  Teams und Grok Bot beim kurzen Anordnen nach rund 1 ms übernehmen, während
  vzctl noch 124 ms benötigte. Die Messung erfasst die Freigabe im Prototyp.
  Für interaktives Tiling bleiben der Ressourcenbedarf
  vieler laufender Streams, die Eingabe während der Bewegung und der Wechsel
  vom skalierten Standbild zum frisch gezeichneten Fenster offene Fragen.
- Für eigene Terminals wollen wir Ghosttys [Metal-Renderer](https://ghostty.org/docs/features)
  nutzen. Die dafür betrachtete [Einbettungsschnittstelle](https://github.com/ghostty-org/ghostty/blob/main/include/ghostty.h)
  ist intern. Eine festgelegte Ghostty-Version und ein schmaler Adapter sollen
  Änderungen abfangen. Der Integrationsaufwand ist zu prüfen.

## Erste Versuche

Der [Animationsprototyp](../Experiments/WindowAnimation/README.md) prüft
Bewegung, Größenänderung und Umkehr mit AppKit und Accessibility. Im
[Live-Test mit drei Apps](../Experiments/WindowAnimation/LiveTest.md) blockierten
synchrone AX-Aufrufe auf dem Hauptthread die anderen Fenster. Das Experiment
begrenzt deshalb die Zahl laufender Aufträge auf einen pro Fenster und
überspringt überholte Zwischenziele.

| Versuch | Worauf wir achten |
| --- | --- |
| Ein Fenster verschieben, dann skalieren | Positions- und Größenänderungen getrennt messen |
| Zwei Fenster tauschen, vier neu anordnen | Langsame Apps, Abstände und zeitlicher Versatz |
| Während der Bewegung umkehren oder per Maus eingreifen | Kein Sprung zum alten Ziel, keine nachgeholten Frames |
| Workspace mit eigenen und fremden Fenstern wechseln | Fokus, sichtbare Restkanten und benachbarte Displays |
| HyprMac bei ausgeblendeten Fenstern beenden | Fenster erreichbar, Terminalprozess läuft weiter |

Für jeden Versuch Systemversion, Displayfrequenz und beteiligte Apps festhalten.
Die Dauer der Accessibility-Aufrufe, tatsächlich sichtbare Bildwechsel,
Eingabeverzögerung und CPU-Last getrennt erfassen. Ein schneller API-Aufruf
allein belegt keine flüssige Darstellung.
